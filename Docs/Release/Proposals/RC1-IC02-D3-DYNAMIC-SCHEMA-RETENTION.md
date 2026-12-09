# IC02/D3 — bounded dynamic schema plan retention

**PREPARED_NOT_RUN / REVIEW_REQUIRED.** 2026-12-09; S03-T06. Source base IC01 `a2c7e1e8c1e3757a1049ae2478d8f23a87084500`; test-first candidate `e060146185ca85aa9b21fd79f4acee15b442d75d`. No native RED or GREEN is claimed.

## Proposed internal policy

Keep the existing 256-entry maximum and use a 33,554,432 logical-byte aggregate retention ceiling per WireValidator, aligned with the existing ClientFrozenWirePlanCache ceiling (not a public API, caller-configurable limit or process memory claim). Internal test instantiation may lower these bounds. The pinned Swift-JSON 1.9.0 raw compiler overload uses one meter for document admission (JSONSchemaDocument calls JSONAdmission.value) and compilation. Retention charges each unique schema's `peakLogicalRetainedBytes` report conservatively, with count separately bounding dictionary entry overhead. No new key/plan serialization, additional parser or schema engine. Dictionary membership and accounting commit synchronously under the actor. Use subtraction before addition to prevent overflow. A miss at the count or byte ceiling still compiles and evaluates, without retaining its plan and without evicting warm plans. No outputSchema is erased, and no response, authority or caller value is cached. Cancellation propagates; an offline compile failure remains invalidResponse and cannot publish a plan. The frozen process-local cache remains separate and unchanged.

## Witnesses

New four functions in ClientDynamicSchemaBudgetCases: count exhaustion preserves warm entries and validates uncached misses; exact inclusive byte boundary and no-retain on later miss; oversized plans still evaluate both valid and invalid values; failed compile leaves retention unchanged. Existing 257-schema churn and offline failure tests are unchanged. Run applicable native Debug/Release and combined catalog/authority tests, recording exact source/lock, named results and raw exits. No native compiler or runtime execution in this checkpoint.

## Residuals

D2 catalog count/byte atomic admission and in-flight snapshots, aggregate I/O, D4 resource/extension identity policy, D5 effective authorization context and D6 exact combined proof remain open. D3 context-lifetime decisions remain subject to D5. The byte ceiling bounds only the charged retained schema-plan cache, not transient compilation, all in-flight calls, process RSS, host-returned values or all Client state. No dependency, manifest, product, frozen schema or public surface change. No merge, workflow dispatch or release approval.
