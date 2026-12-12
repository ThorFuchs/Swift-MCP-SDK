// SPDX-License-Identifier: Apache-2.0
import JSON
@testable import MCPClient
import Testing

@Suite(.serialized) struct ClientDynamicSchemaBudgetCases {
    @Test func countExhaustionKeepsWarmPlanAndValidatesMisses() async throws {
        let validator = WireValidator(frozenPlans: ClientFrozenWirePlanCache(),
                                      maximumDynamicSchemas: 1)
        let integer = try JSONParser().parse(#"{"type":"integer"}"#)
        let string = try JSONParser().parse(#"{"type":"string"}"#)
        let number = try JSONParser().parse("1")
        let text = JSON.string("one")
        #expect(try await validator.conforms(number, to: integer))
        let before = await validator.dynamicSchemaSnapshot
        #expect(before.count == 1 && before.retainedBytes > 0)

        for _ in 0..<2 {
            #expect(try await validator.conforms(text, to: string))
            #expect(try await !validator.conforms(number, to: string))
        }
        let after = await validator.dynamicSchemaSnapshot
        #expect(after.count == 1 && after.retainedBytes == before.retainedBytes)
        #expect(await validator.retainsDynamicSchema(integer))
        #expect(await !validator.retainsDynamicSchema(string))
        #expect(try await !validator.conforms(text, to: integer))
    }

    @Test func byteLimitIsInclusiveAndWarmPlanSurvivesUnadmittedMiss() async throws {
        let integer = try JSONParser().parse(#"{"type":"integer"}"#)
        let string = try JSONParser().parse(#"{"type":"string"}"#)
        let number = try JSONParser().parse("1")
        let text = JSON.string("one")
        let measuring = WireValidator(frozenPlans: ClientFrozenWirePlanCache())
        #expect(try await measuring.conforms(number, to: integer))
        let measured = await measuring.dynamicSchemaSnapshot
        try #require(measured.count == 1 && measured.retainedBytes > 0)
        let validator = WireValidator(frozenPlans: ClientFrozenWirePlanCache(),
                                      maximumDynamicRetainedBytes: measured.retainedBytes)
        #expect(try await validator.conforms(number, to: integer))
        let full = await validator.dynamicSchemaSnapshot
        #expect(full.count == 1 && full.retainedBytes == measured.retainedBytes)
        #expect(try await validator.conforms(text, to: string))
        #expect(try await !validator.conforms(number, to: string))
        let after = await validator.dynamicSchemaSnapshot
        #expect(after.count == 1 && after.retainedBytes == full.retainedBytes)
        #expect(await validator.retainsDynamicSchema(integer))
        #expect(await !validator.retainsDynamicSchema(string))
    }

    @Test func oversizedPlanIsEvaluatedWithoutRetention() async throws {
        let frozen = ClientFrozenWirePlanCache()
        let validator = WireValidator(frozenPlans: frozen, maximumDynamicRetainedBytes: 1)
        let schema = try JSONParser().parse(#"{"type":"integer"}"#)
        let valid = try JSONParser().parse("1")
        let invalid = JSON.string("not an integer")
        for _ in 0..<2 {
            #expect(try await validator.conforms(valid, to: schema))
            #expect(try await !validator.conforms(invalid, to: schema))
        }
        let snapshot = await validator.dynamicSchemaSnapshot
        #expect(snapshot.count == 0 && snapshot.retainedBytes == 0)
        #expect(await !validator.retainsDynamicSchema(schema))
        let frozenSnapshot = await frozen.snapshot
        #expect(frozenSnapshot.compilations == 0 && frozenSnapshot.definitions == 0)
    }

    @Test func failedCompilationDoesNotConsumeRetainedBudget() async throws {
        let validator = WireValidator(frozenPlans: ClientFrozenWirePlanCache())
        let schema = try JSONParser().parse(#"{"type":"integer"}"#)
        let remote = try JSONParser().parse(#"{"$ref":"https://schemas.example.invalid/probe.json"}"#)
        let value = try JSONParser().parse("1")
        #expect(try await validator.conforms(value, to: schema))
        let before = await validator.dynamicSchemaSnapshot
        do {
            _ = try await validator.conforms(value, to: remote)
            Issue.record("offline schema compilation failure bypassed")
        } catch ClientError.invalidResponse(_) {
        } catch {
            Issue.record("unexpected error: \(error)")
        }
        let after = await validator.dynamicSchemaSnapshot
        #expect(after.count == before.count && after.retainedBytes == before.retainedBytes)
        #expect(await validator.retainsDynamicSchema(schema))
        #expect(await !validator.retainsDynamicSchema(remote))
    }
}
