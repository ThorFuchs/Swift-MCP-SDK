# P05-R6-B — graph-bound native fixture infrastructure

**TOOLING_PREPARED / LOCAL_PURE_CONTROLS_PASS / NATIVE_NOT_RUN / OPERATOR_REQUIRED / REVIEW_REQUIRED.** Refs #51, #50, #46 (separate SEC04 experiment). The native diagnostic deliberately retains the exact R5 execution candidate, commit 96cde36b1651e0205c260b6ac3cde08ec195bff4, tree fd0b0cf04cc1499b99aba378425ce809550ea389, root lock SHA-256 2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16. R6-A test-source correction is a separate open gate; do not transfer qualification to a new source or the shipping graph.

## Operator Run 007 terminal evidence, 2026-12-10

Summary HOLD at debug-full; exit 1, reason completed, cleanup JOINED, error_type null, elapsed 1296.284076587 s, minimum sampled free bytes 18879553536. Root Debug MRTR 4/4 and focus 36/38 remain historical R5 evidence. No Release execution. Seven exact operator-return SHA-256 identities are embedded in the launcher (six receipt/log files and driver). The preflight independently rehashes local files and checks the Run 007 preflight links to Runs 003–006, completed graph/discovery/focus/full command receipts, exact summary stages, effective focus classifier output and actual 27-pin workspace checkouts. Raw artifacts have not been independently rehashed here. The operator's Sampling diagnostics confirm four effective schema flag triples all true, and eight successful wire/direct paths with one sampling host call, wire=2/direct=0 exchanges, null diagnostics. This corroborates R6-A, not its new native negative controls.

## Scope and preparation

- Server STDIO: 15 functions, 20 cases; Client STDIO: 5/5; Client STDIO lifecycle: 7/7; standalone example: 2/2. Total 29 functions, minimum 34 cases. Exact names read back from six original Swift test files. No modifications to those files.
- Build StdioFixture from Tools/StdioFixture and ExampleStdioServer from Examples/StdioServer. Both original lock blobs pinned; 13 identical remote dependency identities in each. All repository locations/kinds agree with root lock. Exactly two records differ: swift-collections 1.7.5/f96b909e1a9e469620bc5037c1e24e00153f376f -> 1.6.0/a0cb0954ecb21e4e31b0070e6ed5674e8556685a; swift-async-algorithms 1.1.7/13713a4ffdee8abd929f92568ee9462a46ae26e0 -> 1.1.5/3da39bbc4e687d4192af7c9cf4eab805745a0b9c. Copy complete exact root pin records for the known subset. Retain originHash initially; allow locked resolver to produce its own bytes only if all 13 pin records remain identical. Preserve original/derived/resolved lock evidence; never alter checked-in locks or root lock.
- Separate staged detached R5 worktree, fresh independent per-package scratch and shared isolated cache, isolated HOME/TMPDIR. Worktree add changes shared Git administrative metadata only, not active source files. Preparation does not build or write to the root scratch/cache. Locked-only SwiftPM resolution, no fallback to unrestricted resolver; actual graph and workspace audit checks canonical local SDK identity/name/path (filesystem basename), every remote identity, URL/version, actual revision, and clean checkout. Before/after graph checks, lock bytes immutable after resolve. Unexpected inventory, origin-hash refusal, package incompatibility, build failure or low disk means HOLD.
- Build configuration chosen explicitly: debug or release. Verify executable path, native ELF64 x86_64 header, executable permission, SHA-256 before/after. Actual EOF smoke: no protocol stdout on empty input, readiness on stderr followed by clean exit marker (StdioFixture zero ownership or ExampleStdioServer joined=1 active=0). This is only a smoke test, not the 34 real test cases. Keep executable beside generated resources; no copying or stub substitution.
- Replay requires separate explicit opt-in to root scratch/cache mutation. R5 remains active and exact. Revalidate prepared summary, original/derived/resolved locks, all command receipts, graph audits and artifact digests; preserve preparation receipt inventory and bindings. Set MCP_STDIO_FIXTURE and MCP_EXAMPLE_STDIO only for scoped swift test commands. Warm test build rather than assume old binaries. Four independent groups run serially, joined process receipts; ordinary test RED retained while other groups continue. Process/guard failure stops. Generalized multi-target classifier reconciles observed/reported counts and exact named markers including all six cases of malformedFramingPoisonsOnlyOwnedChild. All 29 named functions and 34 minimum cases plus exit zero required. Root graph audits before/after. Historical and preparation evidence integrity checked at exit. No uncontrolled resolution, deletion, network isolation assertion, merge, explicit workflow dispatch or release admission.

## Local validation

Exact launcher blob c138b4bb190952aed01c2eb817707485d2f3bc21; SHA-256 32066f4f9be0e8e00dc6b88f5a266a04abbf9d7b9b9fab4187916969630cd8e1; 31,268 bytes. Python AST parse PASS, self-test 23/23 PASS (pin projection, negative pin inventory/location/revision/format, exact test inventory, multi-run/classifier including six-case witness, negative/positive smoke markers). CLI help exit 0; execute without opt-in rejected; replay execute without scratch consent rejected; prepare with scratch-consent flag rejected. Local and remote Git blob match. Exact external lock comparison and six-source inventory reviewed via repository. These are isolated pure controls, not execution of actual resolver/build/smoke or native replay, not an end-to-end launcher validation. Native preflight required. Existing 16 GiB entry/4 GiB live guards retained. Extra separate build data may exhaust available space; stop and review, no blind cleanup.

## Operator sequence

Use a fresh detached tooling checkout of this reviewed branch head. Native Ubuntu 24.04 x86_64 / Swift 6.4.2, exclusive host window. Keep /workspaces/rc1-p05-source-r1 on exact R5; do not switch it to the tooling head or R6-A.

```bash
python3 -B Tools/Qualification/RemoteLinux/p05_r6b_fixtures.py --phase prepare --configuration debug
```

Only after READY_TO_ATTEMPT_NOT_QUALIFIED and operator confirmation:

```bash
python3 -u -B Tools/Qualification/RemoteLinux/p05_r6b_fixtures.py --phase prepare --configuration debug --execute --host-window-confirmed
```

Fresh /workspaces/rc1-p05-r6b-debug-prepare-001/summary.json must report FIXTURES_READY_PENDING_REVIEW. Review its evidence, then separately preflight and execute replay:

```bash
python3 -B Tools/Qualification/RemoteLinux/p05_r6b_fixtures.py --phase replay --configuration debug
python3 -u -B Tools/Qualification/RemoteLinux/p05_r6b_fixtures.py --phase replay --configuration debug --execute --host-window-confirmed --reuse-root-scratch
```

Replay output /workspaces/rc1-p05-r6b-debug-replay-001; success FIXTURE_SCOPE_PASS_PENDING_REVIEW is scoped R5 only. Use separate release phases only after Debug review and storage re-admission. Explicit --attempt N and matching --prepared-attempt N can allocate fresh evidence paths; never blindly retry or overwrite a failed attempt. All prior receipt directories and fixture resource bundles remain local. R6-A native verification, R6-C, R6-D, R6-E and final shipping graph still open.
