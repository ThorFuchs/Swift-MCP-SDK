// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol

/// A disjoint finite reserve debited from the parent before any request work.
/// The reserve is conservatively consumed in full, including independent caps.
/// One primary encoding and, only after an eligible result-encoding limit
/// failure before delivery, one independently prepaid correlated error encoding.
/// No account is supplied to a provider, replenished, or used to retry a write.
actor TerminalResponse {
    // Internal accounting observation is used by existing HTTPAccountingTests.
    let account: RequestBudget
    private let recovery: RequestBudget?
    let maximumBytes: Int
    let copyMultiplier: UInt64, fixedWork: UInt64
    private var used = false
    private var recoveryID: RequestID?

    static func reserve(from parent: RequestBudget, work: UInt64, maximumBytes: Int, copyMultiplier: UInt64 = 1, fixedWork: UInt64 = 0) async throws -> TerminalResponse {
        guard (1...8).contains(copyMultiplier), fixedWork <= 1_000_000 else { throw CoreFailure.invalidPolicy }
        let ticket = try await parent.reserveTerminal(work)
        try await parent.settle(ticket, report: .init(version: 1, workUnits: work, subsystems: ticket.subsystems))
        var caps = Dictionary(uniqueKeysWithValues: RequestBudget.Subsystem.allCases.map { ($0, ticket.subsystems[$0]!) })

        // Use the existing 4096-unit minimum as a small error allowance,
        // plus the same fixed transport charge. Keep at least the original
        // minimum in the primary reserve. Both children are paid by this
        // single original ticket; no emergency work is added on failure.
        let errorWork = 4096 + fixedWork
        var fallback: RequestBudget? = nil
        if work >= 4096 + errorWork, caps.values.allSatisfy({ $0 > errorWork }) {
            let errorCaps = Dictionary(uniqueKeysWithValues: RequestBudget.Subsystem.allCases.map { ($0, errorWork) })
            for key in RequestBudget.Subsystem.allCases { caps[key]! -= errorWork }
            fallback = try RequestBudget(workUnits: errorWork, subsystemLimits: errorCaps)
        }
        let primaryWork = work - (fallback == nil ? 0 : errorWork)
        return try .init(account: RequestBudget(workUnits: primaryWork, subsystemLimits: caps),
                         recovery: fallback, maximumBytes: maximumBytes, copyMultiplier: copyMultiplier, fixedWork: fixedWork)
    }

    private init(account: RequestBudget, recovery: RequestBudget?, maximumBytes: Int, copyMultiplier: UInt64, fixedWork: UInt64) {
        self.account = account; self.recovery = recovery; self.maximumBytes = maximumBytes
        self.copyMultiplier = copyMultiplier; self.fixedWork = fixedWork
    }

    func encode(id: RequestID?, result: JSON?, error: ModernProtocolError?) async throws -> Data {
        try Task.checkCancellation()
        if used {
            // Consume permission before suspension, including on mismatch.
            // Retain the original request's exact ID spelling; never recover
            // an unrelated request or an error-encoding/transport failure.
            let expected = recoveryID
            recoveryID = nil
            guard case .standard(.internalError)? = error, result == nil,
                  let expected, let id, id.value == expected.value, let recovery else { throw CoreFailure.limit }
            return try await encodeOn(recovery, id: expected, result: nil, error: .standard(.internalError))
        }
        used = true
        let resultAttempt = result != nil && error == nil
        do {
            return try await encodeOn(account, id: id, result: result, error: error)
        } catch {
            // The caller has not elected or invoked the terminal sink yet.
            // Permit recovery only for ordinary finite capacity exhaustion,
            // not malformed accounting, arithmetic overflow or cancellation.
            if resultAttempt, let id, recovery != nil, Self.isRecoverableLimit(error) {
                try Task.checkCancellation()
                recoveryID = id
            }
            throw error
        }
    }

    private static func isRecoverableLimit(_ error: any Error) -> Bool {
        if let failure = error as? JSONFailure {
            return failure.category == .resource && failure.code == .limitExceeded
        }
        if let failure = error as? RequestBudget.Failure { return failure == .exhausted }
        // The only CoreFailure.limit in encodeOn is the finite byte check
        // (copy arithmetic is separately classified below).
        return error as? CoreFailure == .limit
    }

    private func encodeOn(_ account: RequestBudget, id: RequestID?, result: JSON?, error: ModernProtocolError?) async throws -> Data {
        var limits = JSONLimits.balanced
        limits[.outputBytes] = UInt64(maximumBytes)
        let value: JSON
        if let error {
            value = try await account.performJSON(limits: limits) { try ErrorEnvelope.make(error, id: id, limits: $0) }
        } else {
            guard let result, let id else { throw CoreFailure.invalidOutput }
            struct Response: Encodable { let jsonrpc = "2.0"; let id: JSON; let result: JSON }
            value = try await account.performJSON(limits: limits) {
                try JSONValueEncoder(options: .init(limits: $0)).encodeWithReport(Response(id: id.value, result: result))
            }
        }
        let bytes = try await account.performJSON(limits: limits) { try WireCodec.write(value, limits: $0) }
        guard bytes.count <= maximumBytes else { throw CoreFailure.limit }
        let copies = UInt64(bytes.count).multipliedReportingOverflow(by: copyMultiplier)
        let charge = copies.partialValue.addingReportingOverflow(fixedWork)
        guard !copies.overflow, !charge.overflow else { throw RequestBudget.Failure.invalidReport }
        try await account.consume(charge.partialValue)
        return bytes
    }
}
