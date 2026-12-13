// SPDX-License-Identifier: Apache-2.0
import Synchronization

/// One structured deadline election for a consuming response writer. The
/// writer remains in its owning task; the watchdog owns only a close signal.
/// Completion, expiry and cancellation are mutually exclusive. Expiry closes
/// the actual channel; it cannot start another response or replenish a budget.
final class HTTPWriteDeadline: Sendable {
    enum Outcome: Sendable, Equatable { case pending, completed, expired, cancelled }
    private let state = Mutex(Outcome.pending)
    private let deadline: ContinuousClock.Instant
    private let evidence: HTTPWriteTrace.Binding?
    private let completion = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

    init(duration: Duration, evidence: HTTPWriteTrace.Binding? = nil) {
        let started = ContinuousClock.now
        deadline = started.advanced(by: duration)
        self.evidence = evidence
        evidence?.record(.armed, at:started)
    }

    var outcome: Outcome { state.withLock { $0 } }

    private func elect(_ next: Outcome) -> Bool {
        state.withLock {
            guard $0 == .pending else { return false }
            $0 = next
            // Internal bounded recorder only; no observer callback under election mutex.
            if let evidence {
                switch next {
                case .completed: evidence.record(.completed)
                case .expired: evidence.record(.expired)
                case .cancelled: evidence.record(.cancelled)
                case .pending: break
                }
            }
            return true
        }
    }

    func complete() {
        _ = elect(.completed)
        completion.continuation.finish()
    }

    /// Run as a structured child. The owner calls complete before joining.
    /// A concurrent completion at the deadline may win either election.
    func watch(close: @escaping @Sendable () -> Void,
               onTimeout: @escaping @Sendable () async -> Void) async {
        await withTaskCancellationHandler {
            await withTaskGroup(of: Void.self) { group in
                group.addTask {
                    do { try await Task.sleep(until: self.deadline, clock: .continuous) }
                    catch { return }
                    if self.elect(.expired) {
                        self.evidence?.record(.deadlineCloseRequested)
                        close()
                        await onTimeout()
                        self.evidence?.record(.timeoutHookReturned)
                    }
                }
                group.addTask { for await _ in self.completion.stream {} }
                _ = await group.next()
                group.cancelAll()
            }
        } onCancel: {
            if self.elect(.cancelled) { self.evidence?.record(.cancellationCloseRequested); close() }
            self.completion.continuation.finish()
        }
    }
}
