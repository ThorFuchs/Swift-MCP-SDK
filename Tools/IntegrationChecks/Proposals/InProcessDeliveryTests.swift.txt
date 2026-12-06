// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import JSON
import MCPProtocol
@_spi(MCPInProcess) import MCPServer
import MCPServerTesting

@Suite(.serialized) struct InProcessDeliveryTests {
    private func ingress(_ server: Server, _ bytes: Data, origin: ScalarText) async throws -> AdmittedIngress {
        guard case .request(let ticket) = try await server.inspectIngress(bytes, principal: StateFixture.principal, origin: origin) else {
            throw CoreFailure.invalidInput
        }
        return ticket
    }

    @Test func progressPrecedesOneTerminalWithoutHTTPMode() async throws {
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"in-process","inputSchema":{"type":"object"}}"#)) { _, context in
            #expect(try await context.progress(JSONNumber(integer: 1)))
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await StateFixture.make(ServerCatalog(tools: [tool]))
        let collector = try EventCollector()
        let bytes = StateFixture.request("tools/call", fields: #", "name":"in-process""#, metadata: #", "progressToken":"p""#)
        let ticket = try await ingress(server, bytes, origin: StateFixture.origin)
        try await server.dispatchInProcessEvents(ticket) { try await collector.record($0) }
        let frames = try await collector.snapshot.map { try JSONParser().parseWithReport(Array($0)).result }
        #expect(frames.count == 2)
        #expect(frames.first?.objectValue?["method"]?.stringValue == "notifications/progress")
        #expect(frames.last?.objectValue?["result"] != nil)
        await StateFixture.clean(server)
        #expect(await server.activity.eventBytes == 0)
    }

    @Test func closingOneOriginDoesNotCloseAnother() async throws {
        let server = try await StateFixture.make(ServerCatalog())
        let first = try EventCollector(), second = try EventCollector()
        let a = ScalarText("in-process-a"), b = ScalarText("in-process-b")
        let request = StateFixture.request("subscriptions/listen", fields: #", "notifications":{"toolsListChanged":true}"#)
        let one = try await ingress(server, request, origin: a)
        let two = try await ingress(server, request, origin: b)
        let firstTask = Task { try await server.dispatchInProcessEvents(one) { try await first.record($0) } }
        let secondTask = Task { try await server.dispatchInProcessEvents(two) { try await second.record($0) } }
        do {
            let deadline = ContinuousClock.now.advanced(by: .seconds(10))
            while true {
                let firstCount = await first.snapshot.count, secondCount = await second.snapshot.count
                if firstCount >= 1 && secondCount >= 1 { break }
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
                try await Task.sleep(for: .milliseconds(5))
            }
            await server.closeSubscriptions(for: StateFixture.principal, origin: a)
            try await firstTask.value
            #expect(await server.activity.subscriptions == 1)
            try await server.publish(.toolsChanged, audience: .principal(StateFixture.principal))
            while await second.snapshot.count < 2 {
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
                try await Task.sleep(for: .milliseconds(5))
            }
            await server.closeSubscriptions(for: StateFixture.principal, origin: b)
            try await secondTask.value
        } catch {
            firstTask.cancel(); secondTask.cancel()
            _ = await firstTask.result; _ = await secondTask.result
            throw error
        }
        await StateFixture.clean(server)
        #expect(await server.activity.subscriptions == 0)
        #expect(await server.activity.eventBytes == 0)
    }
}
