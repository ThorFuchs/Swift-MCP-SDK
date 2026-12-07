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
private func sessionServer(tool: ToolRegistration, events: EventPolicy? = nil) async throws -> Server {
    try await Server.make(info:sessionJSON(#"{"name":"session-test","version":"1"}"#),
        catalog:ServerCatalog(tools:[tool]),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("test"),material:Data(repeating:1,count:32))],active:ScalarText("test"),clock:{1000}),events:events)
}
private func expectedSessionCharge(_ server: Server, body: Data) async throws -> Int {
    // Core retained-byte accounting depends on identity byte lengths. The
    // independent UUID has the same encoded length as a real session origin.
    let origin = ScalarText("sdk:inprocess:" + UUID().uuidString.lowercased())
    guard case .request(let ticket) = try await server.inspectIngress(body,principal:sessionPrincipal,origin:origin,acceptNotifications:false) else { throw CoreFailure.invalidInput }
    let charge = max(body.count,ticket.retainedBytes)
    _ = await ticket.discard()
    return charge
}
private func waitForSessions(_ predicate: @escaping @Sendable () -> Bool) async throws {
    let deadline = ContinuousClock.now.advanced(by:.seconds(5))
    while !predicate() {
        guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
        try await Task.sleep(for:.milliseconds(5))
    }
}

private final class RecordingSessionTransport: ClientTransport {
    let session: InProcessSession
    let frames = Mutex<[Data]>([])
    init(session: InProcessSession) { self.session = session }
    func exchange(_ request:OutgoingRequest,receive:@escaping @Sendable (Data) async throws -> Void) async throws {
        try await session.exchange(request) { frame in
            self.frames.withLock { $0.append(frame) }
            try await receive(frame)
        }
    }
}
private enum SessionSinkFailure: Error { case stopped }
private final class SessionLatch: Sendable {
    private struct State: Sendable { var released = false; var continuation: CheckedContinuation<Void,Never>? }
    private let state = Mutex(State())
    func wait() async {
        await withCheckedContinuation { continuation in
            let released = state.withLock { state in
                if state.released { return true }
                state.continuation = continuation; return false
            }
            if released { continuation.resume() }
        }
    }
    func release() {
        let continuation = state.withLock { state in
            state.released = true; let value = state.continuation; state.continuation = nil; return value
        }
        continuation?.resume()
    }
}
private func sessionListRequest(id: Int = 1) -> OutgoingRequest {
    let body = Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"tools/list\",\"params\":{\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{}}}}".utf8)
    return OutgoingRequest(id:.integer(JSONNumber(integer:id)),method:"tools/list",name:nil,body:body)
}

@Suite(.serialized) struct SessionIntegrationTests {
    @Test func malformedBodyUsesTheCanonicalParseError() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let malformed = OutgoingRequest(id:.integer(JSONNumber(integer:1)),method:"tools/list",name:nil,body:Data("{bad".utf8))
        let frames = Mutex<[Data]>([])
        try await session.exchange(malformed) { frame in frames.withLock { $0.append(frame) } }
        let received = frames.withLock { $0 }
        #expect(received.count == 1)
        let frame = try #require(received.first)
        let response = try JSONParser().parseWithReport(Array(frame)).result
        #expect(response.objectValue?["id"]?.isNull == true)
        #expect(try response.objectValue?["error"]?.objectValue?["code"]?.numberValue?.integer(as:Int.self,limits:.balanced) == -32700)
        try await session.close()
    }

    @Test func encodedBodyIsAuthorityNotTransportRoutingMetadata() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let canonical = sessionListRequest(id:1)
        let request = OutgoingRequest(id:.integer(JSONNumber(integer:99)),method:"other",name:"wrong",body:canonical.body,
            parameterHeaders:[(name:"unused",value:String(repeating:"x",count:100_000))])
        let received = Mutex<Data?>(nil)
        try await session.exchange(request) { frame in received.withLock { $0 = frame } }
        let data = try #require(received.withLock { $0 })
        let response = try JSONParser().parseWithReport(Array(data)).result
        #expect(try response.objectValue?["id"]?.numberValue?.integer(as:Int.self,limits:.balanced) == 1)
        #expect(response.objectValue?["result"] != nil)
        try await session.close()
    }

    @Test func slowSinkPreservesEventAndTerminalOrder() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"events","inputSchema":{"type":"object"}}"#)) { _,context in
            #expect(try await context.progress(JSONNumber(integer:1)))
            #expect(try await context.log(.warning,data:.string("safe")))
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool,events:EventPolicy(logRedactor: { $0 }))
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let body = Data(#"{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"events","_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{},"progressToken":"p","io.modelcontextprotocol/logLevel":"debug"}}}"#.utf8)
        let request = OutgoingRequest(id:.integer(JSONNumber(integer:9)),method:"tools/call",name:"events",body:body)
        let frames = Mutex<[Data]>([]), entered = Mutex(false), release = SessionLatch()
        let call = Task { try await session.exchange(request) { frame in
            frames.withLock { $0.append(frame) }
            let first = entered.withLock { value in if value { return false }; value = true; return true }
            if first { await release.wait() }
        } }
        defer { release.release() }
        do {
            try await waitForSessions { entered.withLock { $0 } }
            #expect(await server.activity.requests == 1)
            #expect(frames.withLock { $0.count } == 1)
            release.release(); try await call.value
            let decoded = try frames.withLock { try $0.map { try JSONParser().parseWithReport(Array($0)).result } }
            #expect(decoded.count == 3)
            let progress = try #require(decoded.first), log = try #require(decoded.dropFirst().first), terminal = try #require(decoded.last)
            #expect(progress.objectValue?["method"]?.stringValue == "notifications/progress")
            #expect(log.objectValue?["method"]?.stringValue == "notifications/message")
            #expect(try terminal.objectValue?["id"]?.numberValue?.integer(as:Int.self,limits:.balanced) == 9)
            #expect(terminal.objectValue?["result"] != nil)
            try await session.close()
        } catch { release.release(); call.cancel(); _ = await call.result; try await session.close(); throw error }
    }

    @Test func cancelingReceiveJoinsTheExchangeWithoutRetry() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let entered = Mutex(false), cancelled = Mutex(false), attempts = Mutex(0)
        let call = Task { try await session.exchange(sessionListRequest()) { _ in
            entered.withLock { $0 = true }; attempts.withLock { $0 += 1 }
            do { try await Task.sleep(for:.seconds(600)) }
            catch { cancelled.withLock { $0 = true }; throw error }
        } }
        do {
            try await waitForSessions { entered.withLock { $0 } }
            call.cancel(); await #expect(throws:CancellationError.self) { try await call.value }
            #expect(cancelled.withLock { $0 } && attempts.withLock { $0 } == 1)
            try await session.close()
            let core = await server.activity, owned = await session.activity
            #expect(core.requests == 0 && core.eventBytes == 0 && core.bufferedBytes == 0)
            #expect(owned.active == 0 && owned.queued == 0 && owned.retainedBytes == 0)
        } catch { call.cancel(); _ = await call.result; try await session.close(); throw error }
    }

    @Test func throwingSinkIsNotRetriedAndReleasesOwners() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let attempts = Mutex(0)
        await #expect(throws:SessionSinkFailure.self) {
            try await session.exchange(sessionListRequest()) { _ in attempts.withLock { $0 += 1 }; throw SessionSinkFailure.stopped }
        }
        #expect(attempts.withLock { $0 } == 1)
        try await session.close()
        let core = await server.activity, owned = await session.activity
        #expect(core.requests == 0 && core.bufferedBytes == 0 && core.eventBytes == 0)
        #expect(owned.active == 0 && owned.queued == 0 && owned.retainedBytes == 0)
    }

    @Test func closeCancelsActiveAndQueuedExchangesAndRejectsNewWork() async throws {
        let entered = Mutex(false), cancelled = Mutex(false)
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(600)) }
            catch { cancelled.withLock { $0 = true }; throw error }
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let limits = try InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:1)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let client = Client(transport:session)
        let first = Task { try await client.callTool("hold") }
        var second: Task<ToolResult,any Error>?
        do {
            try await waitForSessions { entered.withLock { $0 } }
            let queued = Task { try await client.callTool("hold") }; second = queued
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.inspected != 2 { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            #expect(await session.activity.queued == 1)
            try await session.close()
            await #expect(throws:(any Error).self) { try await first.value }
            await #expect(throws:(any Error).self) { try await queued.value }
            await #expect(throws:InProcessSession.Failure.closed) { try await session.exchange(sessionListRequest(id:3)) { _ in } }
            #expect(cancelled.withLock { $0 })
            let core = await server.activity, owned = await session.activity
            #expect(core.requests == 0 && core.inspections == 0 && core.bufferedBytes == 0 && core.eventBytes == 0)
            #expect(owned.active == 0 && owned.queued == 0 && owned.retainedBytes == 0)
        } catch { first.cancel(); second?.cancel(); _ = await first.result; if let second { _ = await second.result }; try await session.close(); throw error }
    }

    @Test func gracefulFinishBeforeQueuedListenDoesNotCloseFutureSubscription() async throws {
        let entered = Mutex(false), acknowledged = Mutex(false)
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let limits = try InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:1)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let client = Client(transport:session)
        let first = Task { try await client.callTool("hold") }
        var listen: Task<Void,any Error>?
        do {
            try await waitForSessions { entered.withLock { $0 } }
            let pending = Task { try await client.listen(.init(toolsListChanged:true)) { event in
                if case .acknowledged = event { acknowledged.withLock { $0 = true } }
            } }; listen = pending
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.inspected != 2 { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            #expect(await server.activity.subscriptions == 0)
            try await session.finishSubscriptions()
            release.continuation.finish(); _ = try await first.value
            try await waitForSessions { acknowledged.withLock { $0 } }
            #expect(await server.activity.subscriptions == 1)
            try await session.finishSubscriptions(); try await pending.value; try await session.close()
            #expect(await server.activity.subscriptions == 0)
        } catch {
            release.continuation.finish(); first.cancel(); listen?.cancel(); _ = await first.result
            if let listen { _ = await listen.result }; try await session.close(); throw error
        }
    }

    @Test func cancelledCloseWaiterCannotAbortSharedTeardown() async throws {
        let entered = Mutex(false), cancelling = Mutex(false), release = SessionLatch()
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(600)) }
            catch { cancelling.withLock { $0 = true }; await release.wait(); throw error }
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let client = Client(transport:session)
        let call = Task { try await client.callTool("hold") }
        var firstClose: Task<Void,any Error>?, secondClose: Task<Void,any Error>?
        defer { release.release() }
        do {
            try await waitForSessions { entered.withLock { $0 } }
            let a = Task { try await session.close() }; firstClose = a
            try await waitForSessions { cancelling.withLock { $0 } }
            let b = Task { try await session.close() }; secondClose = b; b.cancel()
            await #expect(throws:InProcessSession.Failure.closed) { try await session.exchange(sessionListRequest(id:2)) { _ in } }
            release.release()
            try await a.value; try await b.value
            await #expect(throws:(any Error).self) { try await call.value }
            try await session.close()
            let core = await server.activity, owned = await session.activity
            #expect(core.requests == 0 && core.bufferedBytes == 0 && core.eventBytes == 0)
            #expect(owned.active == 0 && owned.queued == 0 && owned.retainedBytes == 0)
        } catch {
            release.release(); call.cancel(); _ = await call.result
            if let firstClose { _ = await firstClose.result }; if let secondClose { _ = await secondClose.result }
            throw error
        }
    }

    @Test func realClientExchangeCarriesNegotiatedExtensionNotification() async throws {
        let namespace = ScalarText("com.example/demo"), method = ScalarText("com.example/demo/note")
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"notify","inputSchema":{"type":"object"}}"#)) { _,context in
            try await context.notify(extensionMethod:method,parameters:sessionJSON(#"{"seq":1}"#))
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let ext = ExtensionRegistration(identifier:namespace,settingsSchema:try sessionJSON(#"{"type":"object","properties":{"version":{"const":1}},"required":["version"]}"#),
            notifications:[.init(method:method,parametersSchema:try sessionJSON(#"{"type":"object","properties":{"seq":{"type":"integer"}},"required":["seq"]}"#))])
        let server = try await Server.make(info:sessionJSON(#"{"name":"extension-test","version":"1"}"#),catalog:ServerCatalog(tools:[tool],extensions:[ext]),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("test"),material:Data(repeating:1,count:32))],active:ScalarText("test"),clock:{1000}))
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let transport = RecordingSessionTransport(session:session)
        let client = Client(transport:transport,
            configuration:.init(extensions:[namespace.description:try sessionJSON(#"{"version":1}"#)]))
        let result = try await client.callTool("notify")
        #expect(result.resultType == "complete")
        let decoded = try transport.frames.withLock { try $0.map { try JSONParser().parseWithReport(Array($0)).result } }
        #expect(decoded.count == 2)
        let notification = try #require(decoded.first), terminal = try #require(decoded.last)
        #expect(notification.objectValue?["method"]?.stringValue == method.description)
        #expect(try terminal.objectValue?["id"]?.numberValue?.integer(as:Int.self,limits:.balanced) == 1)
        #expect(terminal.objectValue?["result"] != nil)
        try await session.close()
    }

    @Test func realClientReceivesOrderedProgressAndLogBeforeTerminal() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"events","inputSchema":{"type":"object"}}"#)) { _,context in
            #expect(try await context.progress(JSONNumber(integer:1)))
            #expect(try await context.log(.warning,data:.string("safe")))
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool,events:EventPolicy(logRedactor: { $0 }))
        let session = try InProcessSession(server:server,principal:sessionPrincipal)
        let client = Client(transport:session,configuration:.init(logLevel:.debug))
        let sequence = Mutex<[String]>([])
        let result = try await client.callTool("events",onProgress:{ _ in sequence.withLock { $0.append("progress") } },onLog:{ _ in sequence.withLock { $0.append("log") } })
        sequence.withLock { $0.append("terminal") }
        #expect(result.resultType == "complete")
        #expect(sequence.withLock { $0 } == ["progress","log","terminal"])
        try await session.close()
        let activity = await server.activity
        #expect(activity.requests == 0 && activity.eventBytes == 0 && activity.bufferedBytes == 0)
    }

    @Test func gracefulFinishClosesOnlyTheSelectedSessionSubscriptions() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let first = try InProcessSession(server:server,principal:sessionPrincipal)
        let second = try InProcessSession(server:server,principal:sessionPrincipal)
        let one = Client(transport:first), two = Client(transport:second)
        let firstEvents = Mutex<[String]>([]), secondEvents = Mutex<[String]>([])
        let a = Task { try await one.listen(.init(toolsListChanged:true)) { event in
            switch event { case .acknowledged: firstEvents.withLock { $0.append("ack") }; case .toolsChanged: firstEvents.withLock { $0.append("changed") }; default: break }
        } }
        let b = Task { try await two.listen(.init(toolsListChanged:true)) { event in
            switch event { case .acknowledged: secondEvents.withLock { $0.append("ack") }; case .toolsChanged: secondEvents.withLock { $0.append("changed") }; default: break }
        } }
        do {
            try await waitForSessions { firstEvents.withLock { $0.contains("ack") } && secondEvents.withLock { $0.contains("ack") } }
            #expect(await server.activity.subscriptions == 2)
            try await first.finishSubscriptions(); try await a.value
            #expect(await server.activity.subscriptions == 1)
            try await server.publish(.toolsChanged,audience:.principal(sessionPrincipal))
            try await waitForSessions { secondEvents.withLock { $0.contains("changed") } }
            #expect(!firstEvents.withLock { $0.contains("changed") })
            try await first.close()
            #expect(await server.activity.subscriptions == 1)
            try await second.finishSubscriptions(); try await b.value; try await second.close()
            #expect(await server.activity.subscriptions == 0)
        } catch {
            a.cancel(); b.cancel(); _ = await a.result; _ = await b.result
            try await first.close(); try await second.close(); throw error
        }
    }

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

    @Test func inspectedTicketOverBudgetIsDiscardedWithoutDelivery() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool), request = sessionListRequest()
        let limits = try InProcessSession.Limits(maximumRetainedRequestBytes:request.body.count)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let writes = Mutex(0)
        await #expect(throws:InProcessSession.Failure.saturated) {
            try await session.exchange(request) { _ in writes.withLock { $0 += 1 } }
        }
        #expect(writes.withLock { $0 } == 0)
        let core = await server.activity, owned = await session.activity
        #expect(core.requests == 0 && core.inspections == 0 && core.bufferedBytes == 0)
        #expect(owned.active == 0 && owned.queued == 0 && owned.retainedBytes == 0)
        try await session.close()
    }

    @Test func queuedRequestsRetainTheirBytesAndStartFIFO() async throws {
        let order = Mutex<[Int]>([]), release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,context in
            if case .integer(let number) = context.id {
                let value = try number.integer(as:Int.self,limits:.balanced)
                order.withLock { $0.append(value) }
            }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        func request(_ id:Int) -> OutgoingRequest {
            let body = Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"tools/call\",\"params\":{\"name\":\"hold\",\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{}}}}".utf8)
            return OutgoingRequest(id:.integer(JSONNumber(integer:id)),method:"tools/call",name:"hold",body:body)
        }
        let server = try await sessionServer(tool:tool)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:2))
        let one = request(1), two = request(2), three = request(3)
        let firstCharge = try await expectedSessionCharge(server,body:one.body)
        let secondCharge = try await expectedSessionCharge(server,body:two.body)
        let thirdCharge = try await expectedSessionCharge(server,body:three.body)
        let a = Task { try await session.exchange(one) { _ in } }
        var b: Task<Void,any Error>?, c: Task<Void,any Error>?
        do {
            try await waitForSessions { order.withLock { $0 == [1] } }
            let activeCharge = await session.activity.retainedBytes
            #expect(activeCharge == firstCharge)
            let second = Task { try await session.exchange(two) { _ in } }; b = second
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.inspected != 2 { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            let afterSecond = await session.activity.retainedBytes
            #expect(afterSecond == firstCharge + secondCharge)
            let third = Task { try await session.exchange(three) { _ in } }; c = third
            while await session.activity.inspected != 3 { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            #expect(await session.activity.retainedBytes == firstCharge + secondCharge + thirdCharge)
            third.cancel(); await #expect(throws:CancellationError.self) { try await third.value }
            #expect(await session.activity.retainedBytes == afterSecond)
            let replacement = Task { try await session.exchange(three) { _ in } }; c = replacement
            while await session.activity.inspected != 3 { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            release.continuation.finish(); try await a.value; try await second.value; try await replacement.value
            #expect(order.withLock { $0 } == [1,2,3])
            try await session.close()
            #expect(await session.activity.retainedBytes == 0)
        } catch {
            release.continuation.finish(); a.cancel(); b?.cancel(); c?.cancel(); _ = await a.result
            if let b { _ = await b.result }; if let c { _ = await c.result }
            try await session.close(); throw error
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
        let other = try InProcessSession(server:server,principal:sessionPrincipal)
        let closeFailure = Mutex<InProcessSession.Failure?>(nil), exchangeFailure = Mutex<InProcessSession.Failure?>(nil)
        let inheritedFailure = Mutex<InProcessSession.Failure?>(nil), independentWrites = Mutex(0)
        try await session.exchange(request) { _ in
            do { try await session.close(); Issue.record("reentrant close unexpectedly succeeded") }
            catch let failure as InProcessSession.Failure { closeFailure.withLock { $0 = failure } }
            do { try await session.exchange(request) { _ in }; Issue.record("reentrant exchange unexpectedly succeeded") }
            catch let failure as InProcessSession.Failure { exchangeFailure.withLock { $0 = failure } }
            let inherited = Task { try await session.close() }
            do { try await inherited.value; Issue.record("inherited reentrant close unexpectedly succeeded") }
            catch let failure as InProcessSession.Failure { inheritedFailure.withLock { $0 = failure } }
            try await other.exchange(sessionListRequest(id:2)) { _ in independentWrites.withLock { $0 += 1 } }
        }
        #expect(closeFailure.withLock { $0 } == .reentrantClose)
        #expect(exchangeFailure.withLock { $0 } == .reentrantExchange)
        #expect(inheritedFailure.withLock { $0 } == .reentrantClose)
        #expect(independentWrites.withLock { $0 } == 1)
        try await session.close(); try await other.close()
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

    @Test func queuedDuplicateClientIDIsRejectedBeforeFirstCompletes() async throws {
        let entered = Mutex(0), finished = Mutex(false), rejected = Mutex(false)
        let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 += 1 }
            for await _ in release.stream { break }
            try Task.checkCancellation()
            return try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let limits = try InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:1)
        let session = try InProcessSession(server:server,principal:sessionPrincipal,limits:limits)
        let first = Client(transport:session), second = Client(transport:session)
        let a = Task { try await first.callTool("hold") }
        var b: Task<Void,Never>?
        do {
            try await waitForSessions { entered.withLock { $0 } == 1 }
            let duplicate = Task {
                do { _ = try await second.callTool("hold") }
                catch { rejected.withLock { $0 = true } }
                finished.withLock { $0 = true }
            }
            b = duplicate
            let deadline = ContinuousClock.now.advanced(by:.seconds(1))
            while !finished.withLock({ $0 }) && ContinuousClock.now < deadline { try await Task.sleep(for:.milliseconds(5)) }
            #expect(finished.withLock { $0 } && rejected.withLock { $0 })
            #expect(entered.withLock { $0 } == 1)
            duplicate.cancel(); release.continuation.finish(); _ = try await a.value; await duplicate.value
            try await session.close()
        } catch {
            release.continuation.finish(); a.cancel(); b?.cancel(); _ = await a.result
            if let b { await b.value }; try await session.close(); throw error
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

    @Test func cancelledQueuedInspectionRemainsChargedUntilCleanup() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let inspections = Mutex(0), blocked = Mutex(false), firstEntered = Mutex(false), thirdEntered = Mutex(false)
        let inspectRelease = SessionLatch(), firstRelease = SessionLatch(), thirdRelease = SessionLatch()
        let hooks = InProcessSession.TestHooks(afterInspection: {
            let number = inspections.withLock { $0 += 1; return $0 }
            if number == 2 { blocked.withLock { $0 = true }; await inspectRelease.wait() }
        })
        let session = try InProcessSession(server:server,principal:sessionPrincipal,
            limits:InProcessSession.Limits(maximumActiveExchanges:1,maximumQueuedExchanges:1),testHooks:hooks)
        let first = Task { try await session.exchange(sessionListRequest(id:1)) { _ in
            firstEntered.withLock { $0 = true }; await firstRelease.wait()
        } }
        var second: Task<Void,any Error>?, third: Task<Void,any Error>?, probe: Task<Void,Never>?
        defer { inspectRelease.release(); firstRelease.release(); thirdRelease.release() }
        do {
            try await waitForSessions { firstEntered.withLock { $0 } }
            let queued = Task { try await session.exchange(sessionListRequest(id:2)) { _ in } }; second = queued
            try await waitForSessions { blocked.withLock { $0 } }
            queued.cancel(); firstRelease.release(); try await first.value
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.queued != 0 {
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5))
            }
            let abandoned = await session.activity
            #expect(abandoned.outstanding == 1 && abandoned.nonActive == 1 && abandoned.retainedBytes > 0)
            let replacement = Task { try await session.exchange(sessionListRequest(id:3)) { _ in
                thirdEntered.withLock { $0 = true }; await thirdRelease.wait()
            } }; third = replacement
            try await waitForSessions { thirdEntered.withLock { $0 } }
            let occupied = await session.activity
            #expect(occupied.active == 1 && occupied.outstanding == 2 && occupied.nonActive == 1 && occupied.queued == 0)
            let outcome = Mutex(0)
            let attempt = Task {
                do { try await session.exchange(sessionListRequest(id:4)) { _ in }; outcome.withLock { $0 = 2 } }
                catch InProcessSession.Failure.saturated { outcome.withLock { $0 = 1 } }
                catch { outcome.withLock { $0 = 3 } }
            }; probe = attempt
            let promptDeadline = ContinuousClock.now.advanced(by:.seconds(1))
            while outcome.withLock({ $0 }) == 0 && ContinuousClock.now < promptDeadline { try await Task.sleep(for:.milliseconds(5)) }
            #expect(outcome.withLock { $0 } == 1)
            attempt.cancel(); inspectRelease.release(); await attempt.value
            await #expect(throws:CancellationError.self) { try await queued.value }
            let recovered = await session.activity
            #expect(recovered.active == 1 && recovered.outstanding == 1 && recovered.nonActive == 0)
            let final = Task { try await session.exchange(sessionListRequest(id:5)) { _ in } }
            let recoveryDeadline = ContinuousClock.now.advanced(by:.seconds(5))
            while await session.activity.queued != 1 {
                guard ContinuousClock.now < recoveryDeadline else { final.cancel(); _ = await final.result; throw CoreFailure.deadline }
                try await Task.sleep(for:.milliseconds(5))
            }
            thirdRelease.release(); try await replacement.value; try await final.value
            let done = await session.activity, core = await server.activity
            #expect(done.outstanding == 0 && done.nonActive == 0 && done.retainedBytes == 0)
            #expect(core.requests == 0 && core.inspections == 0 && core.bufferedBytes == 0)
            try await session.close()
        } catch {
            inspectRelease.release(); firstRelease.release(); thirdRelease.release()
            first.cancel(); second?.cancel(); third?.cancel(); probe?.cancel()
            _ = await first.result; if let second { _ = await second.result }; if let third { _ = await third.result }; if let probe { await probe.value }
            try await session.close(); throw error
        }
    }

    @Test func concurrentFinishSaturatesAndCloseJoinsOwnedControl() async throws {
        let tool = ToolRegistration(definition:try sessionJSON(#"{"name":"noop","inputSchema":{"type":"object"}}"#)) { _,_ in
            try sessionJSON(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await sessionServer(tool:tool)
        let entered = Mutex(false), calls = Mutex(0), release = SessionLatch(), closed = Mutex(false)
        let hooks = InProcessSession.TestHooks(beforeFinish: {
            let number = calls.withLock { $0 += 1; return $0 }
            if number == 1 { entered.withLock { $0 = true }; await release.wait() }
        })
        let session = try InProcessSession(server:server,principal:sessionPrincipal,testHooks:hooks)
        let independent = try InProcessSession(server:server,principal:sessionPrincipal)
        let otherClient = Client(transport:independent), events = Mutex<[String]>([])
        let listen = Task { try await otherClient.listen(.init(toolsListChanged:true)) { event in
            switch event { case .acknowledged: events.withLock { $0.append("ack") }; case .toolsChanged: events.withLock { $0.append("changed") }; default: break }
        } }
        var finish: Task<Void,any Error>?, closing: Task<Void,any Error>?
        defer { release.release() }
        do {
            try await waitForSessions { events.withLock { $0.contains("ack") } }
            let operation = Task { try await session.finishSubscriptions() }; finish = operation
            try await waitForSessions { entered.withLock { $0 } }
            #expect(await session.activity.controls == 1)
            await #expect(throws:InProcessSession.Failure.saturated) { try await session.finishSubscriptions() }
            #expect(await session.activity.controls == 1)
            let close = Task { try await session.close(); closed.withLock { $0 = true } }; closing = close
            let deadline = ContinuousClock.now.advanced(by:.seconds(5))
            while !(await session.activity.isClosing) {
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5))
            }
            #expect(!closed.withLock { $0 })
            release.release(); try await operation.value; try await close.value
            #expect(await session.activity.controls == 0)
            #expect(await server.activity.subscriptions == 1)
            try await server.publish(.toolsChanged,audience:.principal(sessionPrincipal))
            try await waitForSessions { events.withLock { $0.contains("changed") } }
            try await independent.finishSubscriptions(); try await listen.value; try await independent.close()
            #expect(await server.activity.subscriptions == 0)
        } catch {
            release.release(); finish?.cancel(); closing?.cancel(); listen.cancel()
            if let finish { _ = await finish.result }; if let closing { _ = await closing.result }; _ = await listen.result
            try await session.close(); try await independent.close(); throw error
        }
    }

}
