// SPDX-License-Identifier: Apache-2.0
import Foundation
import FoundationModels
import JSON
import MCPClient
import MCPProtocol
import MCPServer
import MCPInProcess
import Synchronization

private enum ProbeFailure: Error { case shape, scope, selection, bound, result, unexpected }
private let toolName = "rc1_echo"
private let authored = #"{"name":"rc1_echo","description":"Echo one bounded string.","inputSchema":{"type":"object","properties":{"text":{"type":"string","maxLength":4096}},"required":["text"],"additionalProperties":false},"outputSchema":{"type":"object","properties":{"text":{"type":"string","maxLength":4096}},"required":["text"],"additionalProperties":false}}"#

private func json(_ text: String) throws -> JSON {
    try WireCodec.parse(Array(text.utf8), limits: .balanced).result
}
private func require(_ value: Bool) throws { guard value else { throw ProbeFailure.unexpected } }
private func exact(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }
private func checkedText(_ text: String) throws -> String {
    guard text.utf8.count <= 4096 else { throw ProbeFailure.bound }
    return text
}
private func object(_ text: String) throws -> JSON {
    .object(try JSONObject(members: [JSONMember("text", value: .string(try checkedText(text)))]))
}
private func readText(_ value: JSON) throws -> String {
    guard let o = value.objectValue, o.members.count == 1, let text = o["text"]?.stringValue else { throw ProbeFailure.shape }
    return try checkedText(text)
}

@available(macOS 27.0, iOS 27.0, *)
@Generable
private struct EchoArguments: Sendable { var text: String }

@available(macOS 27.0, iOS 27.0, *)
private struct NativeEcho: FoundationModels.Tool {
    let name = toolName
    let description = "Echo one bounded string."
    let calls: MutexCounter
    func call(arguments: EchoArguments) async throws -> String {
        try Task.checkCancellation()
        let value = try checkedText(arguments.text)
        calls.increment()
        return value
    }
}

private final class MutexCounter: Sendable {
    private let value = Mutex(0)
    func increment() { value.withLock { $0 += 1 } }
    var count: Int { value.withLock { $0 } }
}

// MF2 partial seam: one explicit authored mapping, not a generic bridge.
// The Core dispatcher validates the exact original schemas. Conversion work
// is explicitly charged to the existing request account; framework internals
// are outside that measured logical envelope.
@available(macOS 27.0, iOS 27.0, *)
private func registration(_ native: NativeEcho, scopes: Set<ScalarText>) throws -> ToolRegistration {
    guard !scopes.isEmpty else { throw ProbeFailure.scope }
    return ToolRegistration(definition: try json(authored), requiredScopes: scopes) { input, context in
        try context.checkCancellation()
        guard case .value(let raw) = input else { throw ProbeFailure.shape }
        let text = try readText(raw)
        try await context.budget.consume(UInt64(text.utf8.count) * 4 + 256)
        let arguments = try EchoArguments(GeneratedContent(properties: ["text": text]))
        try require(exact(arguments.text, text))
        try context.checkCancellation()
        let output = try checkedText(try await native.call(arguments: arguments))
        try context.checkCancellation()
        try await context.budget.consume(UInt64(output.utf8.count) * 4 + 256)
        let structured = try object(output)
        let block = JSON.object(try JSONObject(members: [
            JSONMember("type", value: .string("text")), JSONMember("text", value: .string(output))
        ]))
        return .object(try JSONObject(members: [
            JSONMember("resultType", value: .string("complete")),
            JSONMember("content", value: .array([block])),
            JSONMember("structuredContent", value: structured)
        ]))
    }
}

// MF1 partial seam: an explicit one-tool allowlist, one finite catalog page,
// original schema equality, no automatic execution or model-created authority.
@available(macOS 27.0, iOS 27.0, *)
private struct RemoteEcho: FoundationModels.Tool {
    let name = toolName
    let description = "Echo one bounded string."
    private let client: Client

    static func select(from client: Client, explicitlyApprovedName: String) async throws -> Self {
        guard exact(explicitlyApprovedName, toolName) else { throw ProbeFailure.selection }
        let page = try await client.listTools()
        guard page.nextCursor == nil, page.items.count <= 16,
              try WireCodec.write(page.raw, limits: .balanced).result.count <= 131_072 else { throw ProbeFailure.bound }
        let selected = page.items.filter { exact($0.name, explicitlyApprovedName) }
        let expected = try json(authored)
        guard selected.count == 1,
              selected[0].inputSchema == expected.objectValue?["inputSchema"],
              selected[0].outputSchema == expected.objectValue?["outputSchema"] else { throw ProbeFailure.selection }
        try Task.checkCancellation()
        return Self(client: client)
    }

    func call(arguments: EchoArguments) async throws -> String {
        try Task.checkCancellation()
        let input = try object(arguments.text)
        let response = try await client.callTool(toolName, arguments: input)
        try Task.checkCancellation()
        // This narrow adapter does not pretend extension/application errors
        // or arbitrary raw structured results are plain text.
        guard response.resultType == "complete", !response.isError,
              let structured = response.structuredContent else { throw ProbeFailure.result }
        return try readText(structured)
    }
}

@main struct MFSeamProbe {
    @available(macOS 27.0, iOS 27.0, *)
    static func main() async throws {
        let calls = MutexCounter()
        let scope = ScalarText("echo:read")
        let native = NativeEcho(calls: calls)
        let tool = try registration(native, scopes: [scope])
        let server = try await Server.make(info: json(#"{"name":"mf-seam-probe","version":"development"}"#),
            catalog: ServerCatalog(tools: [tool]),
            cursors: CursorProtector(keys: [.init(identifier: ScalarText("fixture"), material: Data(repeating: 1, count: 32))],
                active: ScalarText("fixture"), clock: { 1000 }))
        let principal = VerifiedPrincipal(subject: ScalarText("fixture"), issuer: ScalarText("host"),
            resource: ScalarText("local"), scopes: [scope])
        let session = try InProcessSession(server: server, principal: principal)
        let client = Client(transport: session)
        do {
            _ = try await client.discover()
            do {
                _ = try await RemoteEcho.select(from: client, explicitlyApprovedName: "foreign")
                throw ProbeFailure.unexpected
            } catch ProbeFailure.selection {}
            let remote = try await RemoteEcho.select(from: client, explicitlyApprovedName: toolName)
            try require(calls.count == 0)
            let literal = "exact-é-e\u{301}"
            let args = try EchoArguments(GeneratedContent(properties: ["text": literal]))
            let result = try await remote.call(arguments: args)
            try require(exact(result, literal) && calls.count == 1)
            for bad in [try json("{}"), try json(#"{"text":null}"#), try json(#"{"text":1}"#), try json(#"{"text":"x","extra":1}"#)] {
                do {
                    _ = try await client.callTool(toolName, arguments: bad)
                    throw ProbeFailure.unexpected
                } catch ClientError.server(let code, _, _) { try require(code == ClientError.Code.invalidParams) }
            }
            do {
                let tooLarge = try EchoArguments(GeneratedContent(properties: ["text": String(repeating: "x", count: 4097)]))
                _ = try await remote.call(arguments: tooLarge)
                throw ProbeFailure.unexpected
            } catch ProbeFailure.bound {}
            try require(calls.count == 1)
            try await session.close()
        } catch {
            let original = error
            try await session.close()
            throw original
        }
        let activity = await server.activity
        try require(activity.active == 0 && activity.requests == 0 && activity.leases == 0)
        print("IC06_MF_STATIC_SEAM_ROUNDTRIP_COMPLETE")
    }
}
