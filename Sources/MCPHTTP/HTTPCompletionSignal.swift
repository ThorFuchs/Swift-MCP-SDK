// SPDX-License-Identifier: Apache-2.0

/// One-shot, level-triggered wakeup. Registration and observation live in the
/// owning actor; finish-before-wait is retained. The timer and stream waiter are
/// structured children, and the losing child is cancelled and joined.
final class HTTPCompletionSignal: Sendable {
    private let pair = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))

    func signal() { pair.continuation.finish() }

    func wait(until deadline: ContinuousClock.Instant) async throws {
        try Task.checkCancellation()
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { [self] in
                var iterator = pair.stream.makeAsyncIterator()
                _ = await iterator.next()
                try Task.checkCancellation()
            }
            group.addTask { try await Task.sleep(until: deadline, clock: .continuous) }
            defer { group.cancelAll() }
            _ = try await group.next()
        }
        try Task.checkCancellation()
    }
}

/// The owner actor records completion at removal, not when a polling task
/// happens to notice zero requests. The hard deadline wins ties and cannot be
/// extended by a late completion or by the deadline task being scheduled late.
struct HTTPDrainElection: Sendable {
    enum Outcome: Sendable, Equatable { case completed, expired }
    let deadline: ContinuousClock.Instant
    private(set) var outcome: Outcome?

    init(deadline: ContinuousClock.Instant) { self.deadline = deadline }

    @discardableResult
    mutating func observe(empty: Bool, at now: ContinuousClock.Instant) -> Outcome? {
        if outcome == nil {
            if now >= deadline { outcome = .expired }
            else if empty { outcome = .completed }
        }
        return outcome
    }
}
