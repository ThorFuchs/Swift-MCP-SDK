// SPDX-License-Identifier: Apache-2.0
import Foundation
import MCPClient
import MCPProtocol
import MCPServer

/// A trusted, bounded direct connection to one Core server.
///
/// Give each `Client` its own session. Sharing a session between clients is
/// unsupported because each client allocates request IDs independently.
public actor InProcessSession: ClientTransport {
    public struct Limits: Sendable {
        let maximumActiveExchanges: Int
        let maximumQueuedExchanges: Int
        let maximumRetainedRequestBytes: Int
        public init(maximumActiveExchanges: Int = 16, maximumQueuedExchanges: Int = 16,
                    maximumRetainedRequestBytes: Int = 16_777_216) throws {
            guard (1...1024).contains(maximumActiveExchanges), (1...4096).contains(maximumQueuedExchanges),
                  (1...268_435_456).contains(maximumRetainedRequestBytes) else { throw Failure.invalidLimits }
            self.maximumActiveExchanges = maximumActiveExchanges
            self.maximumQueuedExchanges = maximumQueuedExchanges
            self.maximumRetainedRequestBytes = maximumRetainedRequestBytes
        }
    }
    public enum Failure: Error, Sendable, Equatable {
        case invalidLimits, closed, saturated, nonRequest, reentrantClose, reentrantExchange
    }
    @TaskLocal private static var callbackSession: UUID?
    private enum State { case open, closing, closed }
    private struct Operation {
        let task: Task<Void, any Error>
        let gate: AsyncStream<Void>.Continuation
        var active: Bool
        var charge: Int
        var correlation: RequestCorrelation?
        var inspected: Bool
    }
    private struct Control: Sendable {
        let id: UUID
        let task: Task<Void, Never>
    }
    struct TestHooks: Sendable {
        var afterInspection: (@Sendable () async -> Void)? = nil
        var beforeFinish: (@Sendable () async -> Void)? = nil
    }
    private let server: Server, principal: VerifiedPrincipal, origin: ScalarText, limits: Limits
    private let testHooks: TestHooks
    private let identity = UUID()
    private var state: State = .open
    private var operations: [UUID:Operation] = [:]
    private var queue: [UUID] = []
    private var active = 0, retained = 0
    private var correlations: Set<RequestCorrelation> = []
    private var control: Control?
    private var closing: Task<Void, Never>?

    struct Activity: Sendable {
        let active: Int, queued: Int, retainedBytes: Int, inspected: Int
        let outstanding: Int, nonActive: Int, controls: Int, isClosing: Bool
    }
    var activity: Activity { .init(active:active,queued:queue.count,retainedBytes:retained,
        inspected:operations.values.filter { $0.inspected }.count, outstanding:operations.count,
        nonActive:operations.count - active, controls:control == nil ? 0 : 1, isClosing:state == .closing) }

    public init(server: Server, principal: VerifiedPrincipal, limits: Limits? = nil) throws {
        self.server = server; self.principal = principal; self.limits = try limits ?? Limits()
        self.testHooks = .init()
        // Origin is a stable ownership namespace, not a credential. UUID avoids
        // a process-wide allocator and is never supplied by the caller.
        self.origin = ScalarText("sdk:inprocess:" + UUID().uuidString.lowercased())
    }

    // Internal synchronization points let tests hold owned work across cancellation.
    init(server: Server, principal: VerifiedPrincipal, limits: Limits? = nil, testHooks: TestHooks) throws {
        self.server = server; self.principal = principal; self.limits = try limits ?? Limits()
        self.testHooks = testHooks
        self.origin = ScalarText("sdk:inprocess:" + UUID().uuidString.lowercased())
    }

    public nonisolated func exchange(_ request: OutgoingRequest,
                                     receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        // Routing metadata is not authority for this transport and must not be
        // retained by its bounded queue. Core inspects only the encoded body.
        try await exchangeBody(request.body,receive:receive)
    }

    private func exchangeBody(_ bytes: Data,
                              receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        guard Self.callbackSession != identity else { throw Failure.reentrantExchange }
        try Task.checkCancellation()
        guard state == .open else { throw Failure.closed }
        guard bytes.count <= server.configuration.messageBytes else { throw CoreFailure.limit }
        guard bytes.count <= limits.maximumRetainedRequestBytes - retained else { throw Failure.saturated }
        let starts = active < limits.maximumActiveExchanges
        // Canceled waiters removed from the eligible FIFO still own their
        // inspection and cleanup until finished() releases them.
        guard operations.count < limits.maximumActiveExchanges + limits.maximumQueuedExchanges,
              starts || operations.count - active < limits.maximumQueuedExchanges else { throw Failure.saturated }
        let id = UUID(), gate = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let task = Task { try await self.perform(id,bytes:bytes,receive:receive,gate:gate.stream) }
        operations[id] = .init(task:task,gate:gate.continuation,active:starts,charge:bytes.count,correlation:nil,inspected:false)
        retained += bytes.count
        if starts { active += 1; gate.continuation.yield(()) }
        else { queue.append(id) }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel(); gate.continuation.finish()
        }
    }

    private func perform(_ id: UUID, bytes: Data,
                         receive: @escaping @Sendable (Data) async throws -> Void,
                         gate: AsyncStream<Void>) async throws {
        defer { finished(id) }
        try Task.checkCancellation()
        guard state == .open else { throw Failure.closed }
        // Bounded session admission and body reservation already happened.
        // Inspect queued requests too so a canonical duplicate cannot hide
        // behind a dispatch permit held by another client of this session.
        let result = try await server.inspectIngress(bytes,principal:principal,origin:origin,acceptNotifications:false)
        if let hook = testHooks.afterInspection { await hook() }
        switch result {
        case .notification:
            try Task.checkCancellation()
            guard state == .open else { throw Failure.closed }
            throw Failure.nonRequest
        case .request(let ticket):
            do {
                try Task.checkCancellation()
                guard state == .open else { throw Failure.closed }
                guard var operation = operations[id] else { throw Failure.closed }
                let extra = max(0,ticket.retainedBytes - operation.charge)
                guard extra <= limits.maximumRetainedRequestBytes - retained else { throw Failure.saturated }
                if let correlation = ticket.correlation {
                    guard correlations.insert(correlation).inserted else { throw CoreFailure.duplicate }
                    operation.correlation = correlation
                }
                operation.charge += extra; operation.inspected = true
                retained += extra; operations[id] = operation
                var iterator = gate.makeAsyncIterator()
                guard await iterator.next() != nil else { throw CancellationError() }
                try Task.checkCancellation()
                guard state == .open else { throw Failure.closed }
                let sessionID = identity
                try await server.dispatchInProcessEvents(ticket) { bytes in
                    try await Self.$callbackSession.withValue(sessionID) { try await receive(bytes) }
                }
            } catch {
                _ = await ticket.discard()
                throw error
            }
        }
    }

    private func finished(_ id: UUID) {
        guard let operation = operations.removeValue(forKey:id) else { return }
        retained -= operation.charge
        if let correlation = operation.correlation { correlations.remove(correlation) }
        operation.gate.finish()
        if operation.active { active -= 1 }
        else { queue.removeAll { $0 == id } }
        while state == .open && active < limits.maximumActiveExchanges && !queue.isEmpty {
            let next = queue.removeFirst()
            guard var waiting = operations[next], !waiting.task.isCancelled else { continue }
            waiting.active = true; operations[next] = waiting; active += 1
            waiting.gate.yield(())
        }
    }

    /// Request graceful termination of subscriptions currently registered for this origin.
    /// A concurrent finish returns `Failure.saturated` until the accepted call completes.
    public func finishSubscriptions() async throws {
        guard state == .open else { throw Failure.closed }
        guard control == nil else { throw Failure.saturated }
        let id = UUID(), server = self.server, principal = self.principal, origin = self.origin
        let hook = testHooks.beforeFinish
        let task = Task {
            if let hook { await hook() }
            await server.closeSubscriptions(for:principal,origin:origin)
        }
        control = .init(id:id,task:task)
        await task.value
        if control?.id == id { control = nil }
    }

    /// Cancel and join this session's work without stopping the shared server.
    public func close() async throws {
        guard Self.callbackSession != identity else { throw Failure.reentrantClose }
        if let closing { await closing.value; return }
        guard state == .open else { return }
        state = .closing
        let owned = operations.values.map(\.task), acceptedControl = control
        for operation in operations.values { operation.task.cancel(); operation.gate.finish() }
        let server = self.server, principal = self.principal, origin = self.origin
        let task = Task {
            for operation in owned { _ = await operation.result }
            if let acceptedControl { await acceptedControl.task.value }
            await server.closeSubscriptions(for:principal,origin:origin)
            self.markClosed(controlID:acceptedControl?.id)
        }
        closing = task
        await task.value
    }

    private func markClosed(controlID: UUID?) {
        if let controlID, control?.id == controlID { control = nil }
        state = .closed
    }
}
