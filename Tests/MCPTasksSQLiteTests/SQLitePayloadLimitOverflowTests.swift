// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import MCPTasks
import MCPTasksSQLite
import SQLiteSwift

@Suite struct SQLitePayloadLimitOverflowWitness {
    @Test func nonpositiveLimitIsRejected() async throws {
        await #expect {
            let unexpected = try await SQLiteTaskStore.open(path: ":memory:", maximumPayloadBytes: 0)
            await unexpected.close()
        } throws: { error in
            (error as? SQLiteError)?.code == .invalidConfiguration
        }
    }

    @Test func oversizedLimitIsRejectedWithoutTrap() async throws {
        await #expect {
            let unexpected = try await SQLiteTaskStore.open(path: ":memory:", maximumPayloadBytes: Int.max)
            await unexpected.close()
        } throws: { error in
            (error as? SQLiteError)?.code == .invalidConfiguration
        }
    }

    @Test func fittingBoundaryOpensAndNextValueIsRejected() async throws {
        var configuration = SQLiteConfiguration(path: "unused")
        configuration.storage = .inMemory
        configuration.readerCount = 0
        let limit = (configuration.limits.hardMaxResultBytes - 65536) / 2
        let store = try await SQLiteTaskStore.open(configuration, maximumPayloadBytes: limit)
        do {
            let owner = TaskOwner(issuer: "issuer", subject: "boundary", resource: "server")
            let now = Date(timeIntervalSince1970: 1_800_000_000)
            let record = TaskRecord(id: "boundary", owner: owner, created: now,
                                    expires: now.addingTimeInterval(3600), updated: now)
            try await store.create(record)
            #expect(try await store.load(id: record.id, owner: owner, now: now) == record)
        } catch {
            await store.close()
            throw error
        }
        await store.close()
        await #expect {
            let unexpected = try await SQLiteTaskStore.open(configuration, maximumPayloadBytes: limit + 1)
            await unexpected.close()
        } throws: { error in
            (error as? SQLiteError)?.code == .invalidConfiguration
        }
    }

    @Test func tooSmallAndNegativeHardLimitsAreRejected() async throws {
        for hardLimit in [65536, Int.min] {
            var configuration = SQLiteConfiguration(path: "unused")
            configuration.limits.hardMaxResultBytes = hardLimit
            await #expect {
                let unexpected = try await SQLiteTaskStore.open(configuration, maximumPayloadBytes: 1)
                await unexpected.close()
            } throws: { error in
                (error as? SQLiteError)?.code == .invalidConfiguration
            }
        }
    }
}
