# W1.2 — Linux qualification integration preparation

Status: PREPARED_NOT_RUN / REVIEW_REQUIRED. Separate review branch; no PR #22 or main mutation.
Exact common base `a4ebc93a53e6491ec6587d7f6352d5bee04cbbb9`. LNX01 admitted evidence branch
`37d261da300b6917389ce06b3b1a4d1062b40dc4` is eight commits ahead (eight changed paths); consolidated launcher
branch `9c9f1b4f21b8e23306dbca8d5fb002e42d5be849` is seven commits ahead (twelve changed paths).
Both descend from the exact integration head; zero overlapping changed paths.
The candidate tree combines their exact blobs and deletions with a new focused
loopback feature launcher and this note, preserving both histories.
The only Swift delta from those two branches is test-harness instrumentation
and the scoped Linux curl fix. No production, lock, manifest or active workflow
change. The warm historical LNX01 adapters retain their original identities and
are not general launchers; do not replay them against another candidate.

New first targeted qualification adapter `run_loopback_bearer.py`:
test exact feature commit `181a2dfaddecfe9e28b87be6681c2e6243123040`, tree `5de647c9ade08705f364925f525ae23f324c8a3c`, in a separate
detached checkout and a fresh run directory. Reuses the exact reviewed
process ownership and 27-pin graph/workspace audit implementation; no changes
to its historically pinned blobs. Initial 16 GiB entry/4 GiB live guard,
serial tests, two jobs, allowlisted environment, no artifact transfer,
preserve original/private receipts. Explicit preflight and --execute.
The original exact launcher blob fa5e7bf13fc38e447b1a32415ee0578903a8bad9
passed Python AST syntax and all six synthetic classifier controls in the
analysis container. The successor changes only SDK/tree pins after the
fixture's noncopyable-Mutex correction; successor controls require recheck.
A clean named
aggregate and exact six parameter cases are required, not just exit zero.
It executes the five LoopbackProtectedCases functions (ten cases), not the
whole SDK nor OAuth regression suite. Debug then separately authorized Release.
A broader test inventory and reusable generic qualification contract are still
needed; no platform or dependency/security/release admission follows.

Neither combined tree nor new launcher has executed. Custody reconciliation,
independent review and explicit integration approval precede PR #22 changes.

## Integration tree readback

The first integration preparation tree at 80fe00be5e559aaff5d0ea1b6df05b97a6860012 was read back from GitHub:
738 expected inherited blob/mode entries matched exactly, plus the two
new qualification files (740 total), no mismatches or unexpected paths.
Both parent histories remain reachable. No native execution, no hosted
workflow and no direct update to PR #22. The current launcher is pinned
to the corrected feature fixture successor, not the superseded unexecuted
feature tree. The original launcher and first integration commit remain
addressable.

## Run 001 compile RED / Run 002 warm adapter

Native operator return on `181a2dfaddecfe9e28b87be6681c2e6243123040` / `5de647c9ade08705f364925f525ae23f324c8a3c`: completed
HOLD; actual test command exit 1 / JOINED, 383.096340682 s, both full 27-pin
audits matched, minimum sampled free 17418039296 bytes. No test runtime
started. The recorded error is a Swift Testing macro compile failure.
The test-only successor `20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree `0cdbe7493b7109a34b74b1620e8fe587ccc16301`, changes
only the new test file and its evidence note. Four positive async calls
are evaluated before identical assertions. The independent Swift 6.2.1
reduced macro RED/typecheck GREEN is not native SDK qualification.

`run_loopback_bearer_warm.py` is prepared for the exact new source, not run.
It verifies the historical source/tree, both original reported diagnostic
log SHA-256 values, four stage receipt/command/log pairs, historical cached
27-pin graph, detached source and exact successor delta before mutation.
The historical launcher/classifier blobs remain unchanged. The new adapter
requires exclusive use of Run 001 scratch/cache and the detached source,
16 GiB entry and 4 GiB live guard; no new resolution; new Run 002 receipts.
Only build working data may change. The original top-level files are
inventoried before/after. No native test or admission is implied.

## Run 002 native GREEN / focused baseline regression

Operator returned PASS_SCOPED_PENDING_REVIEW on exact SDK
`20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`; all four stages exit 0/JOINED,
five named test functions (ten cases), both graph audits MATCH, prior receipts
unchanged. Build 73.62 s reported; no raw log transfer. Original Run 001
summary SHA-256 9226c0a52cc186ab0e660824104222ed11c009055c6fffcb0b8a4549ed9adbcc.
The warm adapter has now executed successfully. Separate admission remains
pending. See [feature record](https://github.com/ThorFuchs/Swift-MCP-SDK/commit/a6e2fc65c5996a164d1a76ca97f758cd8cbdd3d2).

Next: `run_loopback_bearer_regressions.py`, PREPARED_NOT_RUN, on the same
detached SDK source and existing scratch/cache, no source changes or
resolution. Eighteen exact existing functions / 25 cases: six OAuth status
functions, four native TLS, four native anonymous/authority and four
client retry functions. All selected source declarations reviewed. The
adapter rehashes Run 002's four stage/log pairs and checks Run 001 inventory,
then requires clean named outcomes and pre/post audits. Seven synthetic
classifier controls are included, not executed at authoring. Entry guard
16 GiB, live guard 4 GiB; exclusive operator use required. Release,
macOS sandbox/independent consumer, supplemental and redirect-negative
witnesses, explicit anonymous credential-refusal and integrated conformance
remain open. No merge or workflow dispatch.

## Run 003 attempt — entry capacity HOLD / warm-only option prepared

Operator output for tooling commit `04229ab57b9590e65d45942c6b40177c4274074c`, regression adapter
blob `568000a3092bef373b45e98fcb02108d8dcea05d`:
`PASS_SYNTHETIC_REGRESSION_CLASSIFIER_ONLY: 7 controls`, followed by
`HOLD: RuntimeError less than 16 GiB entry headroom`.
The original script exits at the read-only entry gate before creating
Run 003, verifying the remaining receipt/graph checks, or starting Swift.
No regression build or test ran; actual available bytes were not reported.
Run 002 feature GREEN remains a separate historical result. No new runtime RED.

Capacity-policy proposal: retain the original 16 GiB default and unchanged
4 GiB live guard. Permit only an explicit operator-selected 12 GiB entry
floor for this specific same-candidate, already-built Debug regression.
This is not a general cold-build, Release or hosted threshold. Run 002 had
17417740288 entry bytes and reported a successful 73.62 s incremental build;
the new run changes neither source nor configuration and reuses the same
scratch/cache. 12 GiB leaves 8 GiB above the live guard at admission, but
is not a capacity proof; an unexpected rebuild can still trigger HOLD.
The successor records the actual free bytes by path and selected floor
at preflight and rechecks immediately before execution. It verifies all
previous source, receipt, graph and named-test requirements unchanged.
No --skip-build, storage deletion, new resolution, workflow or merge.
The 12 GiB option is not authorized by merely authoring it; the maintainer/
operator may explicitly choose it when invoking the pinned adapter.
If even that floor fails, retain HOLD and inspect storage or authorize a
separate capacity decision. No automatic cleanup.
Original attempt and exact launcher remain historically addressable;
new capacity option is PREPARED_NOT_RUN.

## Run 003 — all named regression witnesses positive / aggregate reconciliation pending

Operator return on 2026-12-08: explicit 12 GiB warm-only entry policy passed
both checks with 14680920064 free bytes (13.67 GiB) at each reported path;
4 GiB live guard unchanged. Seven synthetic classifier controls passed.
Exact launcher `226109e7949a18227515b965778079eb8055d3d7`, blob
`de8d54d264b278fe40c32f64db46cc6dc334ce86`; exact SDK
`20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree
`0cdbe7493b7109a34b74b1620e8fe587ccc16301`, 27-pin lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Swift 6.4.2 release toolchain / native x86_64 / Debug; network not isolated.

Run 002 historical four stage/log pairs verified by operator-executed
adapter. Summary SHA-256 `2c3523f86bf9e9269108a80ac351c84552a157f69e8068d1b94ceeccf3956c62`;
stdout `db984cc3c42147bb05c131a8edd86e95d66a4e9eef7ad3bf3eb499779b338afb`;
stderr `a30372827037c31d8b4972932a0fa97f2daba8bb7dc1325268777a0f4bd6fe13`.
Five exact named pass lines confirmed, including six bind cases.
Observed marker: `LOOPBACK_REVOCATION reader=noResponse siblingActive=true`.
This witnesses the selected revocation/isolation test; it is not evidence
that the revoked client received a graceful terminal MCP response.

Run 003 graph-before, regression and graph-after all completed exit 0 /
JOINED. Both full 27-pin graph/workspace/lock/clean-checkout audits MATCH;
prior receipts unchanged. Actual test exit 0. All 18 named pass lines
present (25 intended cases, including eight malformed bearer cases).
Classifier adverse_test_outcome=false, aggregate=false, one_run=false,
clean=false, final status HOLD. Cumulative named outcomes: 23 functions /
35 intended cases across Runs 002 and 003 on the same execution identity.
No new runtime failure reported. The original 16 GiB capacity HOLD remains
historical.

The existing classifier requires exactly one start and one 18-test
aggregate. The selected functions span three SwiftPM test targets
(MCPHTTPAuthorizationTests: six functions; MCPHTTPTests: eight;
MCPHTTPClientTests: four). Multiple runner boundaries are a plausible
explanation, not yet a verified finding. Raw Run 003 stdout/stderr
start/end markers, actual stage hashes and minimum sampled capacity have
not yet been returned. Do not waive aggregate validation or infer
multiple runs from booleans alone. Next: read-only inspect original
per-stream run markers and verify all three stage receipt/log pairs;
then review any necessary exact multi-run reconciliation without
rerunning tests or altering original receipts. No new scoped admission,
source, classifier, dependency, workflow or release change.

## Run 003 — observed multi-run boundaries / exact offline reconciler

The operator's subsequent read-only check independently rehashed the three
stage log pairs within the Codespace and reported the original summary
SHA-256 `2ecd14f76c821ecb6677780aafd7b3045e5e403c0f3a5f5e0006984283398c01`.
Regression stdout SHA-256:
`df659e9f42fbe5c79181c59a8605a550142421cbb63d88851f7a58c43272ba43`;
stderr:
`94d2324a2f73a436d091b92c7468fc9355a626c7475370b7c8bc3154cfb62366`.
The actual regression command completed in 46.01068925899972 s; minimum
sampled free bytes 14680104960. Across all three stages the lowest sampled
free bytes were 14679834624; guard never triggered. The graph-before
and graph-after stdout digests differ and are preserved as distinct
receipts; historical graph/workspace/lock audits both MATCH.

Actual stdout boundaries (line numbers 1/37, 38/51, 52/75):
8 functions / 1 suite / 33.530 s; 4 / 1 / 0.026 s;
6 / 0 / 0.018 s. Three starts, three successful aggregates.
No corresponding stderr boundaries. This explains the original
single-run classifier HOLD; no runtime failure reported. Target
membership must still be verified within each runner, not inferred
from aggregate counts alone.

New `reconcile_loopback_regression.py` is read-only and exact-run pinned.
It checks the reported summary/log hash anchors, exact stage commands,
exits/cleanup/minimum capacity, predecessor inventories and known
historical hashes; strict per-run membership, case counts, suite counts,
boundaries and original classification. It rejects adverse outcomes,
duplicate/missing/unexpected functions or runs and custody drift.
Twelve synthetic classifier controls are authored, not executed at
authoring. No Swift, checkout, dependency resolution, new build, live
graph audit or historical receipt mutation. Output is a separate
PASS_SCOPED_PENDING_REVIEW only if the entire check succeeds.
This is PREPARED_NOT_RUN pending the operator execution; the original
HOLD remains factual. No source/security/platform/merge admission.

## Run 003 — offline reconciliation executed / PASS_SCOPED_PENDING_REVIEW (2026-12-08)

Operator executed the exact reconciler from `2b96a66eb08a54f4ae6f1b11290eeea3586ca057`, Git blob
`8e0da73d3e3bb3a8fc2a581f83e8efbcb6f730cd`. All 12 synthetic multi-run
classifier controls passed. Separate read-only result:
`PASS_SCOPED_PENDING_REVIEW / OFFLINE_RECEIPT_RECLASSIFICATION_ONLY`.
Original Run 003 summary remains HOLD, SHA-256
`2ecd14f76c821ecb6677780aafd7b3045e5e403c0f3a5f5e0006984283398c01`.
All three anchored stage/log pairs verified; original and predecessor
top-level receipts unchanged. Historical 27-pin audit disposition:
MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS.

| Source-reviewed target membership | Functions | Cases | Suites | Aggregate seconds |
|---|---:|---:|---:|---:|
| MCPHTTPTests | 8 | 8 | 1 | 33.530 |
| MCPHTTPClientTests | 4 | 4 | 1 | 0.026 |
| MCPHTTPAuthorizationTests | 6 | 13 | 0 | 0.018 |
| Total | 18 | 25 | 2 | — |

All named results were associated with their respective successful
runner boundaries; no adverse events, extra or missing named results.
The original single-run aggregate assumption is confirmed as the reason
for Run 003 HOLD. No additional SDK execution or live graph audit occurred.
All results refer to exact SDK `20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree `0cdbe7493b7109a34b74b1620e8fe587ccc16301`, unchanged lock,
native x86_64 Ubuntu 24.04.5 / Swift 6.4.2 Debug. Run 002 and Run 003
cumulative 23 test functions / 35 cases. The original compile RED and
capacity HOLD remain historical. The Control Tower reviewed the exact
reconciler source and operator return, not independently downloaded raw
Codespace bytes.

Recommendation: ACCEPT_SCOPED for these named feature and regression
witnesses, pending explicit maintainer ratification. No general Linux
platform, Release, macOS/sandbox, supplemental route, redirect negative,
explicit anonymous credential-refusal, security/API, dependency, main or
RC1 admission. PR #22 remains unchanged. Do not treat this exact-run
reconciler as a general future classifier; a generic multi-target
qualification entry point remains separate work.

## W1.2 / S08-T03-LB — scoped admission and consumer closure launcher

Maintainer explicitly ratified the exact historical 23 functions / 35
cases native x86_64 Debug on 2026-12-08. See
[admission record](https://github.com/ThorFuchs/Swift-MCP-SDK/commit/0688fc730d23edbb513db7abafdd8b70a9b37bc1).
Historical RED/HOLD records remain unchanged; no independent raw-file
transfer or fresh live audit in offline reconciliation.

New test-only SDK candidate `afffa4d49336f72a2742b522d6ef98f88b662010`, tree `cca4fc56560018d76cad067bfe522b85c10afa61`:
three additional functions for actual supplemental method permission
(default denial, explicit denial, catalog scope denial, positive
provider effect), anonymous credential refusal before provider effects,
and a pinned local client refusing an actual HTTP 307 redirect to a
second loopback port (positive observation control, zero forwarded
requests or bearer). Original test bodies are unchanged; new imports
and appended fixtures only. No production, dependency or lock change.
Native compile/runtime NOT_RUN.

`run_loopback_consumer_closure.py` is PREPARED_NOT_RUN: 26 functions /
38 cases per configuration, strict target-local membership and aggregate
counts, independent of runner order. Twelve synthetic classifier controls
authored, not executed at authoring. Verifies all historical receipts
using the pinned offline reconciler before any change, same detached
source and exclusively reused scratch/cache; new Debug receipt path 004,
Release 005 only after exact new Debug receipt verification. No new
resolution. Default 16 GiB entry/4 GiB live guard; explicit 12 GiB
opt-in available only for this test-only warm Debug attempt (not carried
automatically from the old unchanged-source capacity decision).
Release retains 16 GiB; capacity may HOLD. Do not delete data or
automatically start another host. Separate operator decision for heavy
execution, release, actual signed macOS sandbox consumer and RC1 gates.

## Run 004 — consumer closure native Debug GREEN

Operator executed the unchanged launcher at `8910251ea7d8bf8791ca4ce170e349f6274d1acc`, blob
`be065bfefc05a75705de11059ead805bcbcf1fc2`. Native x86_64 Swift 6.4.2
Debug, SDK `afffa4d49336f72a2742b522d6ef98f88b662010`, tree
`cca4fc56560018d76cad067bfe522b85c10afa61`, unchanged 27-pin lock.
All 12 synthetic controls passed; previous regression receipts
reconciled. Four stages exit 0/JOINED, both live graph audits MATCH,
prior receipts unchanged. Exact three target aggregates: 8/12/6
functions, 8/17/13 cases, 1/3/0 suites; 26 functions/38 cases total.
All three additional security witnesses passed. No offline classifier
repair required. Explicit warm Debug entry 12 GiB; 14679801856 bytes
available at preflight and immediately before execution; unchanged
4 GiB live guard. Raw stage/log digests and minimum sampled capacity
not yet returned to Control Tower. [Feature evidence](https://github.com/ThorFuchs/Swift-MCP-SDK/commit/ef39b7f30361674e51096afeec9520e9ac126313).
Review recommendation ACCEPT_SCOPED on this exact new test-only
candidate, maintainer ratification pending. Prior historical admission
retained without reclassification. Same-candidate optimized Release
remains NOT_RUN, unchanged 16 GiB entry requirement; actual current
capacity must be measured. No new launcher code, SDK source, dependency,
merge or execution authority change.

## Run 005 — optimized Release entry capacity HOLD (2026-12-08)

Operator invoked the read-only Release preflight of the unchanged launcher
`8910251ea7d8bf8791ca4ce170e349f6274d1acc`, blob
`be065bfefc05a75705de11059ead805bcbcf1fc2`.
Twelve synthetic controls passed. Available bytes at each reported path
(/, detached source, /workspaces): 14677688320 (13.67 GiB).
The mandatory 16 GiB entry floor (17179869184 bytes) was missed by
2502180864 bytes (2.33 GiB). The live guard remains 4294967296 bytes.
Preflight stopped at `HOLD: ValueError entry headroom HOLD`, before
the remaining prerequisite/receipt checks, output directory creation
or any Swift Release execution. No new runtime RED; optimized Release
remains NOT_RUN. Historical Run 004 native Debug GREEN unchanged;
its scoped review remains pending ratification.

Next: read-only storage inventory and Run 004 stage receipt anchors.
Do not reduce the Release entry floor, remove workspaces, caches or
evidence, or provision/activate new capacity automatically. A separately
reviewed and explicitly authorized capacity decision is required if the
existing volume remains below the floor. Retain all historical receipts;
any mutable build-data reclamation requires verified ownership,
reproducibility and explicit approval. The existing pinned launcher
remains unchanged. No source, dependency, execution, merge or release
authorization change.

## Run 005 — read-only storage inventory / bounded capacity proposal

Operator inventory reports 14677688320 available bytes on both root and
/workspaces (same observed capacity), three approximately 4 GiB run
directories (LNX01 runs 001 and 002; active loopback feature run 001).
The old LNX01 run 002 scratch/out is approximately 3.3 GiB, scratch
checkouts 216 MiB and cache 235 MiB. No Swift/clang/llbuild process
appeared in the operator's process listing; exclusive ownership must
still be confirmed at execution. The active loopback scratch/out is
approximately 3.3 GiB and must not be reclaimed.

Proposed exact reclaim target, subject to explicit operator approval:
`/workspaces/rc1-linux-run-002/scratch/out` only. The LNX01 review
designates that scratch/cache as mutable working data, not immutable
historical receipts. This sacrifices old LNX01 compiled binaries and
incremental compiler output; later LNX01 execution would require
rebuilding. Preserve all original top-level files, raw logs, source
worktrees, workspace-state.json, dependency checkouts/repositories/cache,
LNX01 run 001, and all other run directories. Verify the existing exact
LNX01 Run 005 offline reconciler before and after the operation and
check the pinned original regression summary and top-level inventories.
Recheck actual free bytes and apply the original 16 GiB Release entry
and 4 GiB live guard. Approximately 3.3 GiB reclaimed would give about
16.97 GiB, but measured free space, not du estimates, is authoritative.
No automatic deletion, capacity modification or Release execution.
The operator must explicitly authorize the exact generated-output
reclamation after checking ownership, that no irreplaceable evidence
resides inside the target and that no process uses it; no wider cleanup.
The preceding capacity HOLD and all native results remain historical.

## Run 005 — optimized Release passed, original capacity HOLD retained

Exact same SDK `afffa4d49336f72a2742b522d6ef98f88b662010`, tree
`cca4fc56560018d76cad067bfe522b85c10afa61`, unchanged 27-pin lock,
native x86_64 Swift 6.4.2 optimized Release. Unchanged launcher
`8910251ea7d8bf8791ca4ce170e349f6274d1acc`, blob `be065bfefc05a75705de11059ead805bcbcf1fc2`.
12 synthetic controls passed; historical regression and exact Run 004
Debug prerequisite verified by launcher. 18204672000 bytes available at
both entry checks, 16 GiB floor and 4 GiB live guard unchanged.
All three stages exit 0/JOINED, both live audits MATCH, prior receipts
unchanged (loopback scope). All 26 named functions/38 cases passed in
three runner groups 8/12/6 functions, 8/17/13 cases. Aggregate seconds
3.798/4.461/0.007. Together with Run 004: 76 case executions on one exact
candidate across Debug/Release. All three added security witnesses pass
in both configurations. No offline classifier repair required.
Original capacity HOLD remains historical.

Free-space increase relative to the blocked preflight: 3526983680 bytes.
The actual storage reclamation and LNX01 before/after verification receipt
were not returned, so their disposition remains unverified. Run 005's
prior_receipts_unchanged covers its loopback predecessors, not LNX01.
Run 004/005 raw logs/minimum sampled free bytes/summary digests not yet
independently obtained. ACCEPT_SCOPED recommended for this exact matrix,
maintainer ratification pending. Signed macOS consumer, wider security,
dependency, platform and final integration gates remain open. No launcher
or SDK source change, merge or release authorization.
