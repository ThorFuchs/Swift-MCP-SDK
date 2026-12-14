// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import MCPServer
@testable import MCPHTTP

@Suite struct HTTPShutdownElectionTests {
    @Test func ownerCompletionBeforeDeadlineCannotBeOverwritten() {
        let origin = ContinuousClock.now
        let deadline = origin.advanced(by:.milliseconds(100))
        var election = HTTPDrainElection(deadline:deadline)
        #expect(election.observe(empty:false,at:origin) == nil)
        #expect(election.observe(empty:true,at:origin.advanced(by:.milliseconds(99))) == .completed)
        #expect(election.observe(empty:true,at:deadline.advanced(by:.seconds(1))) == .completed)
    }

    @Test func hardDeadlineWinsTieAndLateOwnerRemoval() {
        let origin = ContinuousClock.now
        let deadline = origin.advanced(by:.milliseconds(100))
        for elapsed in [Duration.zero,.milliseconds(1)] {
            var election = HTTPDrainElection(deadline:deadline)
            #expect(election.observe(empty:false,at:origin) == nil)
            #expect(election.observe(empty:true,at:deadline.advanced(by:elapsed)) == .expired)
            #expect(election.observe(empty:true,at:deadline.advanced(by:.seconds(1))) == .expired)
        }
        var blocked = HTTPDrainElection(deadline:deadline)
        #expect(blocked.observe(empty:false,at:deadline) == .expired)
        #expect(blocked.observe(empty:true,at:deadline.advanced(by:.milliseconds(1))) == .expired)
    }

    @Test func oneShotSignalRetainsEarlyWakeAndJoinsTimer() async throws {
        let signal = HTTPCompletionSignal()
        signal.signal(); signal.signal()
        let start = ContinuousClock.now
        try await signal.wait(until:start.advanced(by:.seconds(5)))
        #expect(start.duration(to:.now) < .seconds(4))
    }

    @Test func deadlineAndCancellationJoinSignalWaiters() async throws {
        let signal = HTTPCompletionSignal()
        let deadline = ContinuousClock.now.advanced(by:.milliseconds(10))
        try await signal.wait(until:deadline)
        #expect(ContinuousClock.now >= deadline)
        let pending = HTTPCompletionSignal()
        let task = Task { try await pending.wait(until:.now.advanced(by:.seconds(5))) }
        task.cancel()
        do { try await task.value; Issue.record("Cancelled wait returned success") }
        catch is CancellationError {}
    }

    @Test func mailboxFrameWakeDoesNotLoseRendezvous() async throws {
        let mailbox = HTTPResponseMailbox(maximumBytes:32)
        let data = Data([1,2,3])
        async let sending:Void = mailbox.send(data)
        let result = try await mailbox.poll(until:.now.advanced(by:.seconds(2)))
        guard case .frame(let frame) = result else {
            await mailbox.fail(); _ = try? await sending
            Issue.record("Frame wake was lost"); return
        }
        #expect(frame.bytes == data)
        try await mailbox.beginWrite()
        await mailbox.acknowledge()
        try await sending
        await mailbox.finish()
        guard case .finished = try await mailbox.poll(until:.now.advanced(by:.seconds(2))) else {
            Issue.record("Finish wake was lost"); return
        }
    }

    @Test func mailboxFinishAndAbortWakeWithoutPolling() async throws {
        let good = HTTPResponseMailbox(maximumBytes:32)
        async let ending = good.poll(until:.now.advanced(by:.seconds(2)))
        await good.finish()
        guard case .finished = try await ending else { Issue.record("Finish did not wake reader"); return }
        let bad = HTTPResponseMailbox(maximumBytes:32)
        async let reading = bad.poll(until:.now.advanced(by:.seconds(2)))
        await bad.fail()
        do { _ = try await reading; Issue.record("Aborted reader returned success") }
        catch let failure as CoreFailure { #expect(failure == .disconnected) }
    }

    @Test func monitorRearmsFromActualWriteAndRetiresAcknowledgedGeneration() async throws {
        let mailbox = HTTPResponseMailbox(maximumBytes:32)
        let lifetime = ContinuousClock.now.advanced(by:.seconds(5))
        guard case .wait(let wake, let idleDeadline) = await mailbox.monitorStep(until:lifetime,writeTimeout:.seconds(1)) else {
            Issue.record("Idle monitor not waiting"); return
        }
        #expect(idleDeadline == lifetime)
        try await mailbox.beginWrite()
        let start = ContinuousClock.now
        try await wake.wait(until:idleDeadline)
        #expect(start.duration(to:.now) < .seconds(4))
        guard case .wait(let writing,let writeDeadline) = await mailbox.monitorStep(until:lifetime,writeTimeout:.seconds(1)) else {
            Issue.record("Active write not armed"); return
        }
        #expect(writeDeadline < lifetime)
        await mailbox.acknowledge()
        try await writing.wait(until:writeDeadline)
        let oldExpiry = await mailbox.expireWriteElection(.zero)
        #expect(oldExpiry == nil)
        guard case .wait(let finished,_) = await mailbox.monitorStep(until:lifetime,writeTimeout:.seconds(1)) else {
            Issue.record("Acknowledged generation retained"); return
        }
        await mailbox.finish(); await mailbox.writingFinished()
        try await finished.wait(until:lifetime)
        guard case .settled = await mailbox.monitorStep(until:lifetime,writeTimeout:.zero) else {
            Issue.record("Completed monitor did not settle"); return
        }
    }

    @Test func blockedWriteExpiryCannotBecomeGracefulCompletion() async throws {
        let mailbox = HTTPResponseMailbox(maximumBytes:32)
        try await mailbox.beginWrite()
        guard case .writeExpired = await mailbox.monitorStep(until:.now.advanced(by:.seconds(5)),writeTimeout:.zero) else {
            Issue.record("Write expiry did not win"); return
        }
        await mailbox.writingFinished()
        do { try await mailbox.waitForCompletion(); Issue.record("Late finish overwrote abort") }
        catch let failure as CoreFailure { #expect(failure == .disconnected) }
        do { try await mailbox.beginWrite(); Issue.record("New write after abort") }
        catch let failure as CoreFailure { #expect(failure == .disconnected) }
        guard case .settled = await mailbox.monitorStep(until:.now,writeTimeout:.zero) else {
            Issue.record("Duplicate expiry"); return
        }
    }

    @Test func gracefulCompletionCannotBecomeASecondAbort() async throws {
        let mailbox = HTTPResponseMailbox(maximumBytes:32)
        try await mailbox.beginWrite()
        await mailbox.finish(); await mailbox.writingFinished()
        await mailbox.fail()
        try await mailbox.waitForCompletion()
        let expired = await mailbox.expireWriteElection(.zero)
        #expect(expired == nil)
    }
}
