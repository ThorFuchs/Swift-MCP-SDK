// SPDX-License-Identifier: Apache-2.0
import Testing
@testable import MCPTasksClient

@Suite struct TaskRetentionLedgerCases {
    @Test func atomicBatchesPreserveExactKeysAndRejectOverflow() {
        var ledger = TaskRetentionLedger<[UInt8]>(maximumEntries: 3, maximumBytes: 100)
        let a = Array("é".utf8), b = Array("e\u{301}".utf8)
        #expect(a != b)
        let accepted = ledger.admit([(a, 30), (b, 40)])
        #expect(accepted && ledger.count == 2 && ledger.retainedBytes == 70)
        let rejected = ledger.admit([([1], 30), ([2], 0)])
        #expect(!rejected && ledger.count == 2 && ledger.retainedBytes == 70 && !ledger.contains([1]))
        let overflow = ledger.admit([(a, UInt64.max)])
        #expect(!overflow && ledger.retainedBytes == 70)
        let replaced = ledger.admit([(a, 20), ([1], 40)])
        #expect(replaced && ledger.count == 3 && ledger.retainedBytes == 100)
        let beyondCount = ledger.admit([([2], 0)])
        #expect(!beyondCount)
        let shrink = ledger.admit([([1], 0)])
        #expect(shrink && ledger.count == 3 && ledger.retainedBytes == 60)
    }

    @Test func repeatedWeightsReplaceRatherThanDoubleCharge() {
        var ledger = TaskRetentionLedger<String>(maximumEntries: 2, maximumBytes: 100)
        let accepted = ledger.admit([("same", 70), ("same", 30), ("other", 70)])
        #expect(accepted && ledger.count == 2 && ledger.retainedBytes == 100)
    }
}
