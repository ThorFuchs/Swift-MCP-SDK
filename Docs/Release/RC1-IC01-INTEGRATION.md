# IC01 — integrated source candidate

**INTEGRATED_SOURCE_PREPARED_NOT_RUN / REVIEW_REQUIRED.** 2026-12-09.

Base 0a39d9dcb506ddac73b5f8141548ae5a5922ccfb, tree c48c014833c1bb29c90dfbc7ecec654b1c3ed3b2. Exact source commit d082a404d728d5cb955bb46287b96868a09873d7, tree 9df36fa429dbbdc6e33ec7ff8465f30f88afc256. See [machine-readable receipt](RC1-IC01-INTEGRATION-RECEIPT.json) for all 78 changed paths, preimages, lane source blobs/modes and final postimages. The nine source lanes contribute 81 path assignments; 73 nonoverlapping paths retain their exact source blob/mode, two tooling removals match their source lane, and three paths are explicitly reconciled. 701 existing entries remain unchanged. The full resulting tree, including Package.swift and Package.resolved, was checked by Git object identity. No active workflow or dependency delta.

## Reconciliation

- Client.swift: scalar catalog identity plus MRTR/Sampling and envelope admission. Both full donor files reconstructed from their exact preimage before combining disjoint hunks.
- NativeListenerTests.swift: H4 actual body-write observation plus Linux curl signal/stop diagnostics. Both full donor files reconstructed before combining disjoint hunks.
- StdioFixture/main.swift: combine teardown/abrupt fixture controls with consumer-result-limit payload and configuration. The conditional teardown/abort catalog and all diagnostics remain. Both donors reconstructed from the common preimage; three reconciled blobs read back exactly.

All original source lanes and historical RED/HOLD and scoped native receipts remain immutable. No original assertion was removed by reconciliation. The original source candidate is not a native-qualified candidate: compile, link, runtime and full external consumers are NOT_RUN. Verify on exact source, not historical donor trees. Retain all original positive and negative controls and run applicable Debug/Release and platform witnesses.

## Next

IC02: agree finite aggregate retention/admission and authority-generation policy before changing semantics; keep validation after schema-plan nonretention. IC03: actual head/static write evidence remains operator-dependent. IC04: [Swift-JSON draft PR #106](https://github.com/ThorFuchs/Swift-JSON/pull/106) preserves opt-in writer candidate; official version, API review, native qualification and SDK WireCodec activation remain open. IC05–IC07 retain their original scope. No RC1 admission or protected action follows from this checkpoint.
