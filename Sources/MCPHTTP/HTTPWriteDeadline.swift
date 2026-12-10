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
    private let completion = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

    init(duration: Duration) {
        deadline = ContinuousClock.now.advanced(by: duration)
    }

    var outcome: Outcome { state.withLock { $0 } }

    private func elect(_ next: Outcome) -> Bool {
        state.withLock {
            guard $0 == .pending else { return false }
            $0 = next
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
                        close()
                        await onTimeout()
                    }
                }
                group.addTask { for await _ in self.completion.stream {} }
                _ = await group.next()
                group.cancelAll()
            }
        } onCancel: {
            if self.elect(.cancelled) { close() }
            self.completion.continuation.finish()
        }
    }
}
