// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
@testable import MCPClient
import Testing

private enum BudgetScriptFailure: Error { case unexpectedRequest }

private struct BudgetStep: Sendable {
    let method: String
    var name: String? = nil
    var cursor: String? = nil
    let result: String
    var progress: Bool = false
    var cancel: Bool = false
}

private actor BudgetTransport: ClientTransport {
    nonisolated let mirrorsToolParameters = true
    private var steps: [BudgetStep]
    private(set) var callHeaders: [[String]] = []
    init(_ steps: [BudgetStep]) { self.steps = steps }
    var remaining: Int { steps.count }

    func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        let params = try WireCodec.parse(Array(request.body), limits: .balanced).result.objectValue?["params"]?.objectValue
        guard let step = steps.first, step.method == request.method,
              step.name.map(ScalarText.init) == request.name.map(ScalarText.init),
              step.cursor.map(ScalarText.init) == params?["cursor"]?.stringValue.map(ScalarText.init) else {
            throw BudgetScriptFailure.unexpectedRequest
        }
        steps.removeFirst()
        if request.method == "tools/call" {
            callHeaders.append(request.parameterHeaders.map { "\($0.name): \($0.value)" }.sorted())
        }
        if step.cancel {
            withUnsafeCurrentTask { $0?.cancel() }
            try Task.checkCancellation()
        }
        if step.progress {
            guard let token = params?["_meta"]?.objectValue?["progressToken"]?.stringValue else {
                throw BudgetScriptFailure.unexpectedRequest
            }
            try await receive(Data(#"{"jsonrpc":"2.0","method":"notifications/progress","params":{"progressToken":"\#(token)","progress":1}}"#.utf8))
        }
        let id = String(decoding: try WireCodec.write(request.id.value, limits: .balanced).result, as: UTF8.self)
        try await receive(Data(#"{"jsonrpc":"2.0","id":\#(id),"result":\#(step.result)}"#.utf8))
    }
}

// All interpolated values below are controlled synthetic inputs.
private func budgetTool(_ name: String, header: String = "Region", type: String = "number") -> String {
    #"{"name":"\#(name)","inputSchema":{"type":"object","properties":{"region":{"type":"string","x-mcp-header":"\#(header)"}}},"outputSchema":{"type":"object","required":["value"],"properties":{"value":{"type":"\#(type)"}}}}"#
}
private func budgetList(_ tools: [String], cursor: String? = nil, next: String? = nil) -> BudgetStep {
    let tail = next.map { ",\"nextCursor\":\"\($0)\"" } ?? ""
    return .init(method: "tools/list", cursor: cursor, result: #"{"resultType":"complete","ttlMs":0,"cacheScope":"private","tools":[\#(tools.joined(separator: ","))]\#(tail)}"#)
}
private func budgetCall(_ name: String, value: String, progress: Bool = false) -> BudgetStep {
    .init(method: "tools/call", name: name, result: #"{"resultType":"complete","content":[{"type":"text","text":"ok"}],"structuredContent":{"value":\#(value)}}"#, progress: progress)
}
private func budgetArguments() throws -> JSON {
    try JSONParser().parse(#"{"region":"west"}"#)
}

@Suite(.serialized) struct ClientCatalogBudgetCases {
    @Test func independentOverflowIsAtomicAndKeepsHeadersSchemasAndRejections() async throws {
        let transport = BudgetTransport([
            budgetList([budgetTool("old", header: "Old"), budgetTool("bad", header: "Bad Header")]),
            budgetList([budgetTool("old", header: "New", type: "string"), budgetTool("extra")], cursor: "independent"),
            budgetCall("old", value: "1"), budgetCall("old", value: #""wrong""#),
            budgetList([budgetTool("fresh", header: "Fresh", type: "string")]),
            budgetCall("fresh", value: #""ok""#)
        ])
        let client = Client(transport: transport, maximumCatalogEntries: 2)
        _ = try await client.listTools()
        let before = await client.catalogRetentionSnapshot
        let rejected = await client.rejectedTools
        #expect(before.entries == 2 && rejected.map(\.name) == ["bad"])
        await #expect(throws: ClientError.invalidResponse("tool catalog retention limit exceeded")) {
            _ = try await client.listTools(cursor: "independent")
        }
        #expect(await client.catalogRetentionSnapshot == before)
        #expect(await client.rejectedTools == rejected)
        let args = try budgetArguments()
        #expect(try await client.callTool("old", arguments: args).text == "ok")
        await #expect(throws: ClientError.invalidResponse("structuredContent of old does not match its outputSchema")) {
            _ = try await client.callTool("old", arguments: args)
        }
        #expect(try await client.listTools().items.map(\.name) == ["fresh"])
        #expect(await client.rejectedTools.isEmpty)
        #expect(try await client.callTool("fresh", arguments: args).text == "ok")
        #expect(await transport.callHeaders == [["Mcp-Param-Old: west"], ["Mcp-Param-Old: west"], ["Mcp-Param-Fresh: west"]])
        #expect(await transport.remaining == 0)
    }

    @Test func failedContinuationPreservesEmptyCursorChainForRetry() async throws {
        let transport = BudgetTransport([
            budgetList([budgetTool("first")], next: ""),
            budgetList([budgetTool("second"), budgetTool("third")], cursor: ""),
            budgetList([budgetTool("second")], cursor: ""),
            budgetCall("first", value: "1"), budgetCall("second", value: "2")
        ])
        let client = Client(transport: transport, maximumCatalogEntries: 2)
        #expect(try await client.listTools().nextCursor == "")
        let before = await client.catalogRetentionSnapshot
        #expect(before.entries == 1 && before.observedNames == 1)
        await #expect(throws: ClientError.invalidResponse("tool catalog retention limit exceeded")) {
            _ = try await client.listTools(cursor: "")
        }
        #expect(await client.catalogRetentionSnapshot == before)
        #expect(try await client.listTools(cursor: "").nextCursor == nil)
        let after = await client.catalogRetentionSnapshot
        #expect(after.entries == 2 && after.observedNames == 0)
        #expect(try await client.callTool("first").text == "ok")
        #expect(try await client.callTool("second").text == "ok")
        #expect(await transport.remaining == 0)
    }

    @Test func exactByteBoundaryAndCursorAccounting() async throws {
        let first = budgetTool("old")
        let measure = Client(transport: BudgetTransport([budgetList([first])]))
        _ = try await measure.listTools()
        let measured = await measure.catalogRetentionSnapshot
        try #require(measured.retainedBytes > 0)
        let transport = BudgetTransport([
            budgetList([first]), budgetList([first], next: String(repeating: "x", count: 100)),
            budgetList([]), budgetList([first])
        ])
        let client = Client(transport: transport, maximumCatalogEntries: 2, maximumCatalogRetainedBytes: measured.retainedBytes)
        _ = try await client.listTools()
        let full = await client.catalogRetentionSnapshot
        #expect(full.retainedBytes == measured.retainedBytes)
        await #expect(throws: ClientError.invalidResponse("tool catalog retention limit exceeded")) {
            _ = try await client.listTools()
        }
        #expect(await client.catalogRetentionSnapshot == full)
        _ = try await client.listTools()
        #expect(await client.catalogRetentionSnapshot.retainedBytes == 0)
        _ = try await client.listTools()
        #expect(await client.catalogRetentionSnapshot == full)
        #expect(await transport.remaining == 0)
    }

    @Test func inFlightPinSurvivesRefreshAndReleasesOnCompletion() async throws {
        let transport = BudgetTransport([
            budgetList([budgetTool("old", header: "Old")]),
            budgetCall("old", value: "1", progress: true),
            budgetList([budgetTool("fresh", header: "Fresh", type: "string")]),
            budgetCall("fresh", value: #""ok""#)
        ])
        let client = Client(transport: transport, maximumCatalogEntries: 1)
        _ = try await client.listTools()
        let args = try budgetArguments()
        let result = try await client.callTool("old", arguments: args, onProgress: { _ in
            let pinned = await client.catalogRetentionSnapshot
            #expect(pinned.pinnedEntries == 1 && pinned.pinnedBytes > 0)
            do {
                _ = try await client.listTools()
                await #expect(throws: ClientError.invalidResponse("tool catalog in-flight retention limit exceeded")) {
                    _ = try await client.callTool("fresh", arguments: args)
                }
                #expect(await client.catalogRetentionSnapshot.pinnedEntries == 1)
            } catch { Issue.record("reentrant catalog refresh failed: \(error)") }
        })
        #expect(result.text == "ok")
        let released = await client.catalogRetentionSnapshot
        #expect(released.entries == 1 && released.pinnedEntries == 0 && released.pinnedBytes == 0)
        #expect(try await client.callTool("fresh", arguments: args).text == "ok")
        #expect(await transport.callHeaders == [["Mcp-Param-Old: west"], ["Mcp-Param-Fresh: west"]])
        #expect(await transport.remaining == 0)
    }

    @Test func validationFailureAndCancellationBothReleasePin() async throws {
        var cancelled = budgetCall("old", value: "1")
        cancelled.cancel = true
        let transport = BudgetTransport([
            budgetList([budgetTool("old")]),
            budgetCall("old", value: #""wrong""#),
            cancelled, budgetCall("old", value: "1")
        ])
        let client = Client(transport: transport, maximumCatalogEntries: 1)
        _ = try await client.listTools()
        await #expect(throws: ClientError.invalidResponse("structuredContent of old does not match its outputSchema")) {
            _ = try await client.callTool("old")
        }
        let afterFailure = await client.catalogRetentionSnapshot
        #expect(afterFailure.pinnedEntries == 0 && afterFailure.pinnedBytes == 0)
        // The controlled transport cancels only this child task, not the test.
        let call = Task { try await client.callTool("old") }
        do {
            _ = try await call.value
            Issue.record("cancelled transport returned success")
        } catch is CancellationError {
        } catch { Issue.record("unexpected cancellation result: \(error)") }
        let afterCancellation = await client.catalogRetentionSnapshot
        #expect(afterCancellation == afterFailure)
        #expect(try await client.callTool("old").text == "ok")
        #expect(await transport.remaining == 0)
    }
}
