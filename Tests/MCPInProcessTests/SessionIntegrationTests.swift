// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPProtocol
import MCPServer
import MCPClient
@testable import MCPInProcess

private func sessionJSON(_ text: String) throws -> JSON {
    try JSONParser().parseWithReport(Array(text.utf8)).result
}
private let sessionPrincipal = VerifiedPrincipal(subject:ScalarText("session-test"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
private func sessionServer(tool: ToolRegistration) async throws -> Server {
    try await Server.make(info:sessionJSON(#"{"name":"session-test","version":"1"}"#),
        catalog:ServerCatalog(tools:[tool]),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("test"),material:Data(repeating:1,count:32))],active:ScalarText("test"),clock:{1000}))
}
private func waitForSessions(_ predicate: @escaping @Sendable () -> Bool) async throws {
    let deadline = ContinuousClock.now.advanced(by:.seconds(5))
    while !predicate() {
        guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
        try await Task.sleep(for:.milliseconds(5))
    }
}

@Suite(.serialized) struct SessionIntegrationTests {
    @Test func independentClientsWithSameIDHaveIndependentOrigins() async throws {
        let entered = Mutex(0), origins = Mutex<Set<ScalarText>>([])
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,context in
            entered.withLock { $0 += 1 }; origins.withLock { _ = $0.insert(context.origin) }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let first = try InProcessSession(server:server,principal:sessionPrincipal)
        let second = try InProcessSession(server:server,principal:sessionPrincipal)
        let a = Client(transport:first), b = Client(transport:second)
        let firstCall = Task { try await a.callTool("hold") }
        let secondCall = Task { try await b.callTool("hold") }
        do {
            try await waitForSessions { entered.withLock { $0 } == 2 }
            #expect(origins.withLock { $0.count } == 2)
            release.continuation.finish()
            #expect(try await firstCall.value.resultType == "complete")
            #expect(try await secondCall.value.resultType == "complete")
            try await first.close(); try await second.close()
        } catch {
            release.continuation.finish(); firstCall.cancel(); secondCall.cancel()
            _ = await firstCall.result; _ = await secondCall.result
            try await first.close(); try await second.close()
            throw error
        }
    }

    @Test func byteSaturationRejectsBeforeCoreInspection() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let limits = try InProcessSession.Limits(maximumRetainedRequestBytes:1)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let body = Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}"#.utf8)
        let request = OutgoingRequest(id:.integer(JSONNumber(integer:1)),method:"tools/list",name:nil,body:body)
        await #expect(throws:InProcessSession.Failure.saturated) { try await session.exchange(request) { _ in } }
        #expect(await server.activity.inspections == 0)
        #expect(await session.activity.retainedBytes == 0)
        try await session.close()
    }

    @Test func queuedCancellationReleasesBoundedAdmission() async throws {
        let entered = Mutex(0)
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 += 1 }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let limits = try InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:1,maximumRetainedRequestBytes:65_536)
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let client = Client(transport:session)
        let first = Task { try await client.callTool("hold") }
        var queued: Task<ToolResult, any Error>?
        do {
            try await waitForSessions { entered.withLock { $0 } == 1 }
            let second = Task { try await client.callTool("hold") }; queued = second
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.queued != 1 {
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
                try await Task.sleep(for:.milliseconds(5))
            }
            let body = Data(#"{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}}"#.utf8)
            let third = OutgoingRequest(id:.integer(JSONNumber(integer:3)),method:"tools/list",name:nil,body:body)
            await #expect(throws:InProcessSession.Failure.saturated) { try await session.exchange(third) { _ in } }
            second.cancel()
            await #expect(throws:CancellationError.self) { try await second.value }
            #expect(await session.activity.queued == 0)
            release.continuation.finish(); #expect(try await first.value.resultType == "complete")
            try await session.close()
            let final = await session.activity
            #expect(final.active == 0 && final.queued == 0 && final.retainedBytes == 0)
        } catch {
            release.continuation.finish(); first.cancel(); queued?.cancel()
            _ = await first.result; if let queued { _ = await queued.result }
            try await session.close(); throw error
        }
    }

    @Test func receiveCallbackCannotReenterTheSameSession() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let body = Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}}"#.utf8)
        let request = OutgoingRequest(id:.integer(JSONNumber(integer:1)),method:"tools/list",name:nil,body:body)
        let closeFailure = Mutex<InProcessSession.Failure?>(nil), exchangeFailure = Mutex<InProcessSession.Failure?>(nil)
        try await session.exchange(request) { _ in
            do { try await session.close(); Issue.record("reentrant close unexpectedly succeeded") }
            catch let failure as InProcessSession.Failure { closeFailure.withLock { $0 = failure } }
            do { try await session.exchange(request) { _ in }; Issue.record("reentrant exchange unexpectedly succeeded") }
            catch let failure as InProcessSession.Failure { exchangeFailure.withLock { $0 = failure } }
        }
        #expect(closeFailure.withLock { $0 } == .reentrantClose)
        #expect(exchangeFailure.withLock { $0 } == .reentrantExchange)
        try await session.close()
    }

    @Test func rejectedNotificationDoesNotCancelAnOwnedRequest() async throws {
        let entered = Mutex(false), cancelled = Mutex(false)
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            for await _ in release.stream { break }
            do { try Task.checkCancellation() } catch { cancelled.withLock { $0 = true }; throw error }
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let client = Client(transport:session)
        let call = Task { try await client.callTool("hold") }
        do {
            try await waitForSessions { entered.withLock { $0 } }
            let body = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
            let notification = OutgoingRequest(id:.integer(JSONNumber(integer:1)),method:"notifications/cancelled",name:nil,body:body)
            await #expect(throws:InProcessSession.Failure.nonRequest) { try await session.exchange(notification) { _ in } }
            #expect(!cancelled.withLock { $0 })
            release.continuation.finish(); #expect(try await call.value.resultType == "complete")
            try await session.close()
        } catch {
            release.continuation.finish(); call.cancel(); _ = await call.result
            try await session.close(); throw error
        }
    }

    @Test func sharedSessionRejectsOverlappingClientIDsWithoutCrossDelivery() async throws {
        let entered = Mutex(0)
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 += 1 }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let first = Client(transport:session), second = Client(transport:session)
        let call = Task { try await first.callTool("hold") }
        do {
            try await waitForSessions { entered.withLock { $0 } == 1 }
            await #expect(throws:(any Error).self) { try await second.callTool("hold") }
            #expect(entered.withLock { $0 } == 1)
            release.continuation.finish()
            #expect(try await call.value.resultType == "complete")
            try await session.close()
        } catch {
            release.continuation.finish(); call.cancel(); _ = await call.result
            try await session.close()
            throw error
        }
    }
}
