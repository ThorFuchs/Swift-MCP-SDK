// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPProtocol
import MCPServer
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
            #expect(context.principal == StateFixture.principal)
            #expect(context.origin == StateFixture.origin)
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
        #expect(try frames.last?.objectValue?["id"]?.numberValue?.integer(as: Int.self, limits: .balanced) == 1)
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
            let beforePublish = try await second.snapshot.map { try JSONParser().parseWithReport(Array($0)).result }
            #expect(beforePublish.count == 1)
            #expect(beforePublish.first?.objectValue?["method"]?.stringValue == "notifications/subscriptions/acknowledged")
            #expect(beforePublish.first?.objectValue?["result"] == nil)
            try await server.publish(.toolsChanged, audience: .principal(StateFixture.principal))
            while await second.snapshot.count < 2 {
                guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
                try await Task.sleep(for: .milliseconds(5))
            }
            let beforeClose = try await second.snapshot.map { try JSONParser().parseWithReport(Array($0)).result }
            #expect(beforeClose.count == 2)
            #expect(beforeClose.last?.objectValue?["method"]?.stringValue == "notifications/tools/list_changed")
            #expect(beforeClose.last?.objectValue?["result"] == nil)
            await server.closeSubscriptions(for: StateFixture.principal, origin: b)
            try await secondTask.value
            let aFrames = try await first.snapshot.map { try JSONParser().parseWithReport(Array($0)).result }
            let bFrames = try await second.snapshot.map { try JSONParser().parseWithReport(Array($0)).result }
            #expect(aFrames.count == 3 && bFrames.count == 4)
            #expect(aFrames.dropLast().compactMap { $0.objectValue?["method"]?.stringValue } == ["notifications/subscriptions/acknowledged", "notifications/cancelled"])
            #expect(bFrames.dropLast().compactMap { $0.objectValue?["method"]?.stringValue } == ["notifications/subscriptions/acknowledged", "notifications/tools/list_changed", "notifications/cancelled"])
            #expect(try aFrames.last?.objectValue?["id"]?.numberValue?.integer(as: Int.self, limits: .balanced) == 1)
            #expect(try bFrames.last?.objectValue?["id"]?.numberValue?.integer(as: Int.self, limits: .balanced) == 1)
            #expect(aFrames.last?.objectValue?["result"] != nil && bFrames.last?.objectValue?["result"] != nil)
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

private final class InProcessDiagnostics: ServerRequestInstrumentation, Sendable {
    let transports = Mutex<[DiagnosticTransport]>([])
    func withRequest(_ request: DiagnosticRequest,
        operation: @escaping @Sendable () async throws -> DiagnosticOutcome) async throws {
        transports.withLock { $0.append(request.transport) }
        _ = try await operation()
    }
}

extension InProcessDeliveryTests {
    private func waitFor(_ predicate: @escaping @Sendable () async -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while !(await predicate()) {
            guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
            try await Task.sleep(for: .milliseconds(5))
        }
    }
    private func assertIdle(_ server: Server) async {
        let state = await server.activity
        #expect(state.active == 0 && state.queued == 0 && state.requests == 0)
        #expect(state.leases == 0 && state.bufferedBytes == 0 && state.inspections == 0)
        #expect(state.queuedInspections == 0 && state.subscriptions == 0 && state.eventBytes == 0)
    }
    @Test func foreignReusedAndDiscardedIngressCannotBeDispatched() async throws {
        let recorder = InProcessDiagnostics()
        let server = try await StateFixture.make(ServerCatalog())
        let other = try await Server.make(info: StateFixture.json(#"{"name":"other","version":"1"}"#),
            catalog: ServerCatalog(), cursors: StateFixture.cursors(), instrumentation: recorder)
        let request = StateFixture.request("tools/list")
        let ticket = try await ingress(server, request, origin: StateFixture.origin)
        await #expect(throws: CoreFailure.invalidInput) {
            try await other.dispatchInProcessEvents(ticket) { _ in Issue.record("foreign ticket emitted") }
        }
        #expect(recorder.transports.withLock { $0.isEmpty })
        let collector = try EventCollector()
        try await server.dispatchInProcessEvents(ticket) { try await collector.record($0) }
        #expect(await collector.snapshot.count == 1)
        await #expect(throws: CoreFailure.duplicate) {
            try await server.dispatchInProcessEvents(ticket) { _ in Issue.record("reused ticket emitted") }
        }
        let discarded = try await ingress(server, request, origin: StateFixture.origin)
        #expect(await discarded.discard())
        #expect(!(await discarded.discard()))
        await #expect(throws: CoreFailure.duplicate) {
            try await server.dispatchInProcessEvents(discarded) { _ in Issue.record("discarded ticket emitted") }
        }
        await assertIdle(server); await assertIdle(other)
    }
    @Test func expiredIngressDoesNotEmit() async throws {
        let server = try await StateFixture.make(ServerCatalog(), configuration: ServerConfiguration(deadlineMilliseconds: 30))
        let ticket = try await ingress(server, StateFixture.request("tools/list"), origin: StateFixture.origin)
        try await ContinuousClock().sleep(until: ticket.deadline.advanced(by: .milliseconds(1)))
        await #expect(throws: CoreFailure.deadline) {
            try await server.dispatchInProcessEvents(ticket) { _ in Issue.record("expired ticket emitted") }
        }
        await assertIdle(server)
    }
    @Test func diagnosticsAndLegacyDeliveryRemainDistinct() async throws {
        let recorder = InProcessDiagnostics()
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"events","inputSchema":{"type":"object"}}"#)) { _, context in
            #expect(try await context.progress(JSONNumber(integer: 1)))
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await Server.make(info: StateFixture.json(#"{"name":"diagnostics","version":"1"}"#),
            catalog: ServerCatalog(tools: [tool]), cursors: StateFixture.cursors(), instrumentation: recorder)
        let request = StateFixture.request("tools/call", fields: #", "name":"events""#, metadata: #", "progressToken":"p""#)
        let direct = try EventCollector()
        let ticket = try await ingress(server, request, origin: StateFixture.origin)
        try await server.dispatchInProcessEvents(ticket) { try await direct.record($0) }
        #expect(await direct.snapshot.count == 2)
        for mode in [DeliveryMode.stdio, .http] {
            let events = try EventCollector()
            try await server.dispatchEvents(request, principal: StateFixture.principal, origin: StateFixture.origin, mode: mode) { try await events.record($0) }
            #expect(await events.snapshot.count == 2)
            let admitted = try EventCollector()
            let legacyTicket = try await ingress(server, request, origin: StateFixture.origin)
            try await server.dispatchEvents(legacyTicket, mode: mode) { try await admitted.record($0) }
            #expect(await admitted.snapshot.count == 2)
        }
        let one = try EventCollector()
        let listen = StateFixture.request("subscriptions/listen", fields: #", "notifications":{"toolsListChanged":true}"#)
        let nilTicket = try await ingress(server, listen, origin: StateFixture.origin)
        try await server.dispatchEvents(nilTicket, mode: nil) { try await one.record($0) }
        let single = try #require(await one.snapshot.first)
        let value = try JSONParser().parseWithReport(Array(single)).result
        #expect(await one.snapshot.count == 1)
        #expect(try value.objectValue?["error"]?.objectValue?["code"]?.numberValue?.integer(as: Int.self, limits: .balanced) == -32601)
        let override = try EventCollector()
        let overrideTicket = try await ingress(server, listen, origin: StateFixture.origin)
        try await server.dispatchEvents(overrideTicket, mode: nil, diagnosticTransport: .http) { try await override.record($0) }
        let overrideBytes = try #require(await override.snapshot.first)
        let overrideValue = try JSONParser().parseWithReport(Array(overrideBytes)).result
        #expect(await override.snapshot.count == 1)
        #expect(try overrideValue.objectValue?["error"]?.objectValue?["code"]?.numberValue?.integer(as: Int.self, limits: .balanced) == -32601)
        #expect(recorder.transports.withLock { $0 } == [.inProcess, .stdio, .stdio, .http, .http, .inProcess, .http])
        await assertIdle(server)
    }
    @Test func throwingSinkCancelsAndJoinsProviderWithoutRetry() async throws {
        enum SinkFailure: Error { case stopped }
        let cancelled = Mutex(false), writes = Mutex(0)
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _, context in
            _ = try await context.progress(JSONNumber(integer: 1))
            do { try await Task.sleep(for: .seconds(600)) }
            catch { cancelled.withLock { $0 = true }; throw error }
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await StateFixture.make(ServerCatalog(tools: [tool]))
        let request = StateFixture.request("tools/call", fields: #", "name":"hold""#, metadata: #", "progressToken":"p""#)
        let ticket = try await ingress(server, request, origin: StateFixture.origin)
        await #expect(throws: CoreFailure.disconnected) {
            try await server.dispatchInProcessEvents(ticket) { _ in writes.withLock { $0 += 1 }; throw SinkFailure.stopped }
        }
        #expect(writes.withLock { $0 } == 1)
        #expect(cancelled.withLock { $0 })
        await assertIdle(server)
    }
    @Test func slowSinkEnforcesEventBoundAndJoinsProvider() async throws {
        let clock = Mutex(Int64(1000)), entered = Mutex(false), overflowed = Mutex(false), cancelled = Mutex(false), writes = Mutex(0)
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"burst","inputSchema":{"type":"object"}}"#)) { _, context in
            _ = try await context.progress(JSONNumber(integer: 1))
            while !entered.withLock({ $0 }) { try Task.checkCancellation(); await Task.yield() }
            do {
                for n in 2...10 { clock.withLock { $0 += 100 }; _ = try await context.progress(JSONNumber(integer: n)) }
            } catch { overflowed.withLock { $0 = true } }
            do { try await Task.sleep(for: .seconds(600)) }
            catch { cancelled.withLock { $0 = true }; throw error }
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let policy = try EventPolicy(queuedEvents: 1, clock: { clock.withLock { $0 } })
        let server = try await Server.make(info: StateFixture.json(#"{"name":"bounds","version":"1"}"#),
            catalog: ServerCatalog(tools: [tool]), cursors: StateFixture.cursors(), events: policy)
        let request = StateFixture.request("tools/call", fields: #", "name":"burst""#, metadata: #", "progressToken":"p""#)
        let ticket = try await ingress(server, request, origin: StateFixture.origin)
        await #expect(throws: CoreFailure.eventOverflow) {
            try await server.dispatchInProcessEvents(ticket) { _ in
                writes.withLock { $0 += 1 }; entered.withLock { $0 = true }
                while !overflowed.withLock({ $0 }) { try Task.checkCancellation(); await Task.yield() }
            }
        }
        #expect(overflowed.withLock { $0 } && cancelled.withLock { $0 })
        #expect(writes.withLock { $0 } == 1)
        await assertIdle(server)
    }
    @Test func queuedAndActiveCancellationJoinWithoutCrossAdmission() async throws {
        let calls = Mutex(0), cancelled = Mutex(0)
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _, _ in
            calls.withLock { $0 += 1 }
            do { try await Task.sleep(for: .seconds(600)) }
            catch { cancelled.withLock { $0 += 1 }; throw error }
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await StateFixture.make(ServerCatalog(tools: [tool]),
            configuration: ServerConfiguration(activeRequests: 1, queuedRequests: 1, requestsPerPrincipal: 1))
        let first = try await ingress(server, StateFixture.request("tools/call", fields: #", "name":"hold""#, id: "1"), origin: ScalarText("one"))
        let second = try await ingress(server, StateFixture.request("tools/call", fields: #", "name":"hold""#, id: "2"), origin: ScalarText("two"))
        let active = Task { try await server.dispatchInProcessEvents(first) { _ in Issue.record("cancelled active emitted") } }
        var queued: Task<Void, any Error>?
        do {
            try await waitFor { await server.activity.requests == 1 }
            queued = Task { try await server.dispatchInProcessEvents(second) { _ in Issue.record("cancelled queued emitted") } }
            try await waitFor { await server.activity.queued == 1 }
            let pending = try #require(queued)
            pending.cancel()
            await #expect(throws: CancellationError.self) { try await pending.value }
            #expect(calls.withLock { $0 } == 1)
            active.cancel()
            await #expect(throws: CancellationError.self) { try await active.value }
        } catch {
            active.cancel(); queued?.cancel()
            _ = await active.result
            if let queued { _ = await queued.result }
            throw error
        }
        #expect(cancelled.withLock { $0 } == 1)
        await assertIdle(server)
    }
    @Test func disabledNotificationAdmissionDoesNotCancelOwnedRequest() async throws {
        let cancelled = Mutex(false), writes = Mutex(0)
        let tool = ToolRegistration(definition: try StateFixture.json(#"{"name":"hold","inputSchema":{"type":"object"}}"#)) { _, _ in
            do { try await Task.sleep(for: .seconds(600)) }
            catch { cancelled.withLock { $0 = true }; throw error }
            return try StateFixture.json(#"{"resultType":"complete","content":[]}"#)
        }
        let server = try await StateFixture.make(ServerCatalog(tools: [tool]))
        let request = StateFixture.request("tools/call", fields: #", "name":"hold""#, id: "1")
        let ticket = try await ingress(server, request, origin: StateFixture.origin)
        let operation = Task { try await server.dispatchInProcessEvents(ticket) { _ in writes.withLock { $0 += 1 } } }
        do {
            try await waitFor { await server.activity.requests == 1 }
            let notification = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
            let rejected = try await server.inspectIngress(notification, principal: StateFixture.principal,
                origin: StateFixture.origin, acceptNotifications: false)
            guard case .notification(let rejectedCorrelation) = rejected else { throw CoreFailure.invalidOutput }
            #expect(rejectedCorrelation == nil)
            #expect(await server.activity.requests == 1)
            #expect(!cancelled.withLock { $0 })
            // Positive control proves the same envelope really cancels when the host opts in.
            let accepted = try await server.inspectIngress(notification, principal: StateFixture.principal,
                origin: StateFixture.origin, acceptNotifications: true)
            guard case .notification(let acceptedCorrelation) = accepted else { throw CoreFailure.invalidOutput }
            #expect(acceptedCorrelation != nil)
            await #expect(throws: CancellationError.self) { try await operation.value }
        } catch {
            operation.cancel(); _ = await operation.result
            throw error
        }
        #expect(cancelled.withLock { $0 })
        #expect(writes.withLock { $0 } == 0)
        await assertIdle(server)
    }
}
