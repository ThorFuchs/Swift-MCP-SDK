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
