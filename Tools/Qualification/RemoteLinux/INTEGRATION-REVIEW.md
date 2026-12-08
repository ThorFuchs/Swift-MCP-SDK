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
