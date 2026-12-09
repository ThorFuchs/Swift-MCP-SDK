// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
import Testing
@testable import MCPServer

@Suite struct TerminalRecoveryCases {
    private func failedResult(_ terminal: TerminalResponse, id: RequestID) async throws {
        do {
            _ = try await terminal.encode(id: id, result: .string(String(repeating: "x", count: 20_000)), error: nil)
            Issue.record("Expected a finite result encoding failure")
        } catch let failure as JSONFailure {
            #expect(failure.category == .resource && failure.code == .limitExceeded)
        } catch let failure as RequestBudget.Failure {
            #expect(failure == .exhausted)
        } catch let failure as CoreFailure {
            #expect(failure == .limit)
        }
    }

    @Test func boundedRecoveryUsesOnlyPrepaidWorkAndOriginalID() async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let terminal = try await TerminalResponse.reserve(from: parent, work: 32_768, maximumBytes: 128)
        let id = try RequestID(.number(JSONNumber(parsing: "7e1")))
        let before = await parent.snapshot
        #expect(before.settledWork == 32_768 && before.activeReservations == 0)
        try await failedResult(terminal, id: id)
        let error = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        let object = try #require(WireCodec.parse(Array(error), limits: .balanced).result.objectValue)
        #expect(object["result"] == nil)
        #expect(object["id"]?.numberValue?.originalLexeme == "7e1")
        let code = try #require(object["error"]?.objectValue?["code"]?.numberValue)
        #expect(try code.integer(as: Int.self, limits: .balanced) == -32603)
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
        let after = await parent.snapshot
        #expect(after.remaining == before.remaining && after.settledWork == before.settledWork)
        #expect(after.activeReservations == 0)
    }

    @Test func recoveryRejectsDifferentRequestAndCannotBeRetried() async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let terminal = try await TerminalResponse.reserve(from: parent, work: 32_768, maximumBytes: 128)
        let id = try RequestID(.string("original"))
        let other = try RequestID(.string("different"))
        try await failedResult(terminal, id: id)
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: other, result: nil, error: .standard(.internalError))
        }
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
    }

    @Test func minimumReserveRemainsFailClosed() async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let terminal = try await TerminalResponse.reserve(from: parent, work: 4096, maximumBytes: 128)
        let id = try RequestID(.string("original"))
        try await failedResult(terminal, id: id)
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
    }

    @Test func successfulEncodingNeverAuthorizesSecondTerminal() async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let terminal = try await TerminalResponse.reserve(from: parent, work: 32_768, maximumBytes: 128)
        let id = try RequestID(.string("original"))
        let bytes = try await terminal.encode(id: id, result: .string("ok"), error: nil)
        #expect(!bytes.isEmpty)
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
    }

    @Test func primaryErrorFailureCannotUseTheResultRecoveryReserve() async throws {
        let parent = try RequestBudget(workUnits: 64_000_000)
        let terminal = try await TerminalResponse.reserve(from: parent, work: 32_768, maximumBytes: 1)
        let id = try RequestID(.string("original"))
        await #expect(throws: (any Error).self) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
        await #expect(throws: CoreFailure.limit) {
            _ = try await terminal.encode(id: id, result: nil, error: .standard(.internalError))
        }
    }
}
