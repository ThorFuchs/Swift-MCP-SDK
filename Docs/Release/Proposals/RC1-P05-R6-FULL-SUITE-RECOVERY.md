# P05-A R6 — full-suite recovery decomposition

**R5 NATIVE DEBUG FOCUS PASS / DEBUG FULL RED / R6-A SOURCE CANDIDATE / REVIEW_REQUIRED.** Not release admission. Refs #50, #42, #23. Run 007 on R5 `96cde36b1651e0205c260b6ac3cde08ec195bff4`, tree `fd0b0cf04cc1499b99aba378425ce809550ea389`, lock SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`. Operator reports preserve/checkout/graph/debug-build/debug-mrtr/debug-discovery/debug-focus exit 0; MRTR 4/4, focus 36/36 functions and 38 cases, six reconciled runs; debug-full exit 1 and terminal HOLD, prior_receipts_unchanged=true. Release not reached. Full-suite aggregate inventory in supplied excerpt: 21 runs, 853 reported functions, 15 clean target runs (324 functions), six failed target runs (529 functions), 70 issues, 33 distinct failed function names. 820 other reported functions are not listed as failed; not independently established as passed or free of skips. Raw Run 007 receipts, driver, discovery and full logs remain operator-local and require independent verification. One long parameterized issue line was truncated in the diagnostic excerpt; the target aggregate reports 20 issues and the affected function reports six cases in the earlier operator excerpt.

## Bounded failure inventory

| Class | Failed functions | Issues | Disposition |
|---|---:|---:|---|
| Server STDIO subprocess | 15 | 20 | MCP_STDIO_FIXTURE prerequisite absent/unusable |
| Client STDIO | 5 | 5 | Same prerequisite; .notRunning thrown in fixture() |
| Client STDIO lifecycle | 7 | 7 | Same prerequisite; .missingFixture |
| Standalone example | 2 | 2 | MCP_EXAMPLE_STDIO prerequisite absent |
| Sampling authority | 1 | 30 | Historical assertions conflict with P03 effective authority |
| Integer wire lexemes | 2 | 4 | Native 10->1e1, 6080->608e1, 60000->6e4 |
| HTTP H4 observer | 1 | 2 | Correlated interval and clean reading control absent |
| Total | 33 | 70 | HOLD |

Do not equate reported issues with independent production defects. The missing fixture explanation follows the exact guards in SubprocessTests.swift, StdioClientEdgeTests.swift, StdioClientTests.swift, StdioAbruptTeardownTests.swift, StdioRealTeardownTests.swift and ExampleExecutionTests.swift, and the R5 launcher environment, not a successful actual subprocess execution.

## R6-A — sampling authority source correction

Execution candidate `7e087b918e045e8dbe87795c704ca7ae89b0b914`, tree `e4d6b39a625ab39636cfa7b5d317327c96fdff67`, parent R5 tooling `91b951086912b8ebc681f7715602ff1781c69648`. One changed test file, ClientSamplingContractTests.swift, blob `547f4896709e2eecbde3e101c035fa5010f242a0`, +27/-14. P03 root composition deliberately substitutes only JSONValue scalar branch (string/number/boolean/null) for raw historical string/integer/boolean, keeping recursive branches and frozen bytes unchanged. The old test uses effective root() as if it were the raw schema API. Retain the function identity, all four historical probe inputs, raw bundle hash verification and raw three-branch structural witness; update the three outdated expected outcomes to effective positive. Add two negative outer-shape controls (metadata null and array) and keep exact host traces, request counts, continuation and response checks on wire and direct paths. Distinguish effective schema diagnostic marker from historical raw schema. Existing integer-field and other negative tests unchanged. No production, manifest, lock or frozen-reference change.

Independent local Python Draft 2020-12 metadata-only oracle using the two inspected raw definitions (JSONObject/JSONValue), replacing only the scalar list for effective authority: seven metadata probes, 14 paired assertions PASS. This is a transcribed schema subset check, not execution of the Swift encoder, full request/envelope schemas or native SDK tests. Remote edited source readback and exact single-path Git delta verified. Supported Swift 6.4.2 compilation and actual test execution NOT_RUN. Gate: run the existing named authority test on exact R6-A, preserve the seven schema flag triples and six two-path probe outcomes; retain old failure evidence. Check historical raw witness, nested null/fraction acceptance, nonobject refusal, unchanged unrelated integer strictness. No automatic transfer of R5 qualification to new source.

## R6-B — fixture preparation and graph admission

29 affected functions / 34 issues. Build Tools/StdioFixture (StdioFixture) and Examples/StdioServer (ExampleStdioServer) as external packages against the exact admitted SDK source, both Debug and Release. Their checked-in 13-pin locks differ from root 27-pin graph in Swift Collections (1.7.5 vs 1.6.0) and Swift Async Algorithms (1.1.7 vs 1.1.5). Do not silently use separate divergent locks, mutate the historical source or update dependencies. Derive and verify an exact root-pin subset in a separate staged external package preparation transaction, prove local SDK canonical path/identity, actual resolved graph, checkout revisions and clean status, and immutable lock/binary SHA-256 before/after. Reuse vetted graph verification from SEC04 where applicable without transferring its separate shipping-graph admission. Check all other required fixture environment keys and platform applicability from exact test inventory. Pass executable paths only to intended native test subprocesses, separately bound by configuration. Verify actual fixture smoke and all 29 affected functions before integrated replay. Need exact native resolver and artifact witnesses; not prepared/run here. Do not waive tests or substitute stubs.

## R6-C — integer wire interoperability

Two functions / four native issues. Preserve exact existing expected integer lexemes. Swift-JSON 1.9.0 JSONNumber(integer:) has nil originalLexeme; preserved writer falls back to normalized exponent form. Diagnose upstream under IC04. Select explicit bounded interoperable integer rendering for generated integers, preserving actual incoming lexemes and exact decimal semantics; no machine floating point, unbounded exponent expansion or unmetered output. Prove direct writer, typed encoder and SDK discovery/typed-output witnesses at exact pinned revision. No speculative SDK-local workaround or version bump. Requalify final shipping graph separately.

## R6-D — H4 physical writer observation

One function / two issues. Both uninstrumented stalled-writer witnesses pass and all three traces report timeout=1, returned=0, cancelled=1, disconnected=0, unexpected=0, attempted=16, admitted=15, filtered=0, received=986240. H4 nonwritable/pending-write overlap and clean reading-control observations absent. Keep 20ms and ownership requirements. Isolate channel identity, event-loop/pipeline attachment, writable transitions, body write entry/return/throw, accepted connection identity and reading control. Capture actual native diagnostic events without payload or fabricated timing, repeat on admitted lanes. Do not infer head/static/physical-device closure from the functional tests.

## R6-E — replay admission

Preserve terminal Runs 003–007 evidence and exact previous worktrees before source changes. Separate immutable receipts from mutable scratch. Require all R6-A–D gates, approved fixture graph, full discovery inventory and exact source/lock/toolchain, 16/4 GiB guards, no uncontrolled resolution. Then repeat Debug/Release MRTR 4-function and original focus 36/38, full unfiltered suites, graph audits and independent evidence review on the selected candidate. No Run 008 launcher/native execution prepared in this source-only wave; no merge or release action. RC1 HOLD.
