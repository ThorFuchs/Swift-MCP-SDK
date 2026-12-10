// SPDX-License-Identifier: Apache-2.0
import Synchronization
import Testing
@testable import MCPHTTP

private final class DeadlineProbe: Sendable {
    private let counts = Mutex([0, 0])
    func close() { counts.withLock { $0[0] += 1 } }
    func timeout() { counts.withLock { $0[1] += 1 } }
    var snapshot: [Int] { counts.withLock { $0 } }
}

@Suite struct HTTPWriteDeadlineCases {
    @Test func completionJoinsWatchdogWithoutClosingChannel() async {
        let probe = DeadlineProbe()
        let deadline = HTTPWriteDeadline(duration: .seconds(10))
        async let watchdog: Void = deadline.watch(close: { probe.close() }, onTimeout: { probe.timeout() })
        deadline.complete()
        await watchdog
        #expect(deadline.outcome == .completed)
        #expect(probe.snapshot == [0, 0])
    }

    @Test func expiryElectsPhysicalCloseAndTimeoutExactlyOnce() async {
        let probe = DeadlineProbe()
        let deadline = HTTPWriteDeadline(duration: .zero)
        await deadline.watch(close: { probe.close() }, onTimeout: { probe.timeout() })
        deadline.complete()
        #expect(deadline.outcome == .expired)
        #expect(probe.snapshot == [1, 1])
    }

    @Test func parentCancellationClosesOnceWithoutReportingDeadline() async {
        let probe = DeadlineProbe()
        let deadline = HTTPWriteDeadline(duration: .seconds(10))
        let child = Task { await deadline.watch(close: { probe.close() }, onTimeout: { probe.timeout() }) }
        child.cancel()
        await child.value
        deadline.complete()
        #expect(deadline.outcome == .cancelled)
        #expect(probe.snapshot == [1, 0])
    }

    @Test func concurrentCompletionAndExpiryCannotDoubleClose() async {
        for _ in 0..<32 {
            let probe = DeadlineProbe()
            let deadline = HTTPWriteDeadline(duration: .zero)
            async let watchdog: Void = deadline.watch(close: { probe.close() }, onTimeout: { probe.timeout() })
            deadline.complete()
            await watchdog
            #expect(deadline.outcome == .completed || deadline.outcome == .expired)
            #expect(probe.snapshot == (deadline.outcome == .expired ? [1, 1] : [0, 0]))
        }
    }
}
