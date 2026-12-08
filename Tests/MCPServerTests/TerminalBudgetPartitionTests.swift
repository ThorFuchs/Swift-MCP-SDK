// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
@testable import MCPServer

@Suite struct TerminalBudgetPartitionCases {
    @Test(arguments: [UInt64(262_144), 900_000, 1_000_000])
    func terminalReserveKeepsIndependentNumericHeadroom(_ work: UInt64) async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let ticket = try await parent.reserveTerminal(work)
        let numeric = try #require(ticket.subsystems[.numeric])
        #expect(ticket.allowance == work)
        #expect(numeric == min(work, 900_000))
        try await parent.settle(ticket, report: .init(version: 1, workUnits: work, subsystems: ticket.subsystems))
        let snapshot = await parent.snapshot
        #expect(snapshot.remaining == 64_000_000 - work)
        #expect(snapshot.settledWork == work && snapshot.activeReservations == 0)
        #expect(await parent.remaining(.numeric) == 1_000_000 - numeric)
        #expect(await parent.remaining(.numeric) >= 100_000)
        // The general public reservation API is not changed by the partition.
        let ordinary = try RequestBudget(workUnits: 64_000_000)
        let full = try await ordinary.reserve(work, library: true)
        #expect(full.subsystems[.numeric] == work)
        try await ordinary.settle(full, consumed: nil)
    }

    @Test func terminalPartitionRejectsInsufficientNumericHeadroomBeforeReservation() async throws {
        var caps = RequestBudget.defaultSubsystemLimits
        caps[.numeric] = 100_000
        let parent = try RequestBudget(workUnits: 64_000_000, subsystemLimits: caps)
        await #expect(throws: RequestBudget.Failure.exhausted) {
            _ = try await parent.reserveTerminal(4096)
        }
        let snapshot = await parent.snapshot
        #expect(snapshot.isTerminal && snapshot.activeReservations == 0 && snapshot.settledWork == 0)
    }
}
