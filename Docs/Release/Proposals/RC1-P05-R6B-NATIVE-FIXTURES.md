# P05-R6B — Native STDIO/Example fixture qualification

**SOURCE_TOOLING_PREPARED / 36_LOCAL_SYNTHETIC_CONTROLS_PASS / NATIVE_FIXTURE_BUILD_NOT_RUN / REVIEW_REQUIRED / RC1_HOLD.** Stacked on R6-A PR #51. Historical R5 Run 007 on Swift 6.4.2 Ubuntu 24.04 x86_64: 21 full-suite target run aggregates, 853 reported test functions, 70 issues across 33 failing functions, debug MRTR and 36/38 focused contracts GREEN. Four native fixture target groups account for 29 failed functions and 34 issues; missing `MCP_STDIO_FIXTURE` and `MCP_EXAMPLE_STDIO` are evidenced by exact test guards. The remaining sampling, integer wire, and H4 defects are **not** waived by this gate.

## Exact provenance

- R6-A **execution source**: `7e087b918e045e8dbe87795c704ca7ae89b0b914`, tree `e4d6b39a625ab39636cfa7b5d317327c96fdff67`. Root `Package.resolved` SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`; exactly 27 remote pins. Main, original R5 run source `/workspaces/rc1-p05-source-r1`, Runs 003–007 and original package locks must remain immutable.
- Run 007 terminal SHA-256: summary `13a11c970f801a2a0e5ed84105c5eb0c6e9e2e0a859a5effb175f38cd047effa`, preflight `416f095c35a8d8ecacea48e050446e5c0cc8e26941c38f60dcf9f18465748d91`, discovery stdout `f0b21c4b9b1295933a9ef47f72d186416e3c470dc94a7afdb55d0d19efac8e2c`, full receipt `8e10b54c8e91ab4fe8c02a40893edfd2a932d6e3670633daf77e64f576118ae8`, full stdout `a2c7a8ab12c02997411cfe5e4978845a4e0587632cbd9d9df486b4d9214bc4bd`, stderr empty `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`, driver `f1fede295fcb1a3a1ae232e063c3bb9918143fb1c6116af13df3c06a7b573ecc`. Terminal full command exit 1 reason completed cleanup JOINED, 1,296.284s, minimum sampled free 18,879,553,536 bytes, full suite HOLD and prior_receipts_unchanged=true. Tool requires these exact receipts, validates 15 successful and six failed target aggregates, 853 reported test functions, 70 issues and 33 failed functions, and verifies all historical top-level files and driver hashes before/after each build/test.

## Separate staged package roots and graph

1. Read-only preflight requires exact clean detached R6-A source at `/workspaces/rc1-p05-source-r6a-fixtures` and original clean detached R5 source at `/workspaces/rc1-p05-source-r1`. No source switch, reset, deletion, or historical scratch reuse in fixture preparation.
2. On explicit `--execute --host-window-confirmed --staged-pin-reconciliation-confirmed`, create exactly one new `/workspaces/rc1-p05-fixture-r6b-NNN` directory. Only committed `Package.swift` and `Sources/**/*.swift` of `Tools/StdioFixture` and `Examples/StdioServer` are copied there. Only staged manifest local path is rewritten from `../..` or `../../` to the canonical R6-A SDK. All originals stay byte-identical.
3. Stage each `Package.resolved` from the exact root 27-pin lock. Each *staged-only* `swift package --force-resolved-versions resolve` is a bounded, documented resolution transaction: the `originHash` may change with the staged manifest, but all 27 remote pin identities, locations, versions and revisions must equal the root lock exactly. Any pruned/missing/upgraded/substituted pin, new lock field, unexpected filesystem/local identity, or lock change after graph/build **HOLD**. This does not constitute SEC04 shipping-graph admission.
4. `swift package --disable-automatic-resolution show-dependencies --format json` must exhibit exactly one local SDK with manifest name `Swift-MCP-SDK` and identity derived from canonical checkout basename, exact local path, 27 remote URL/version pins, and matching clean checkout revisions in `workspace-state.json`. This follows SEC04's local identity correction while independently retaining all remote-graph constraints.
5. Native `swift build --disable-automatic-resolution --jobs 2 -c debug` builds both staged executables into separate scratch roots; `swift build --show-bin-path` must locate regular executable files within their own scratch path. Capture source hashes, staged lock hashes, binary absolute paths, sizes and SHA-256. No fabricated binaries or alternate fixtures. The `both` option additionally compiles Release executables and independently tests both modes.

## Actual 29-function gate

Run native `swift test` on exact R6-A SDK with the existing mutable Run 003 root scratch/cache (never historical receipts) and explicit `MCP_STDIO_FIXTURE` / `MCP_EXAMPLE_STDIO` environment values bound to freshly built executable paths; `--disable-automatic-resolution --jobs 2 --no-parallel --filter <exact 29 names>`. Separate native debug/release test subprocesses have their own process ownership receipts, stdout/stderr hashes, exit reasons and JOINED cleanup. 15 server STDIO, 5 client STDIO, 7 client lifecycle, 2 example functions = 29 named pass markers, at least 34 test cases because malformed framing has six parameterized cases. Classification reconciles per-target run starts/terminals and rejects duplicate/missing/unexpected functions, failures, skips, known issues, incomplete run groups and nonzero process exit. Never modify production/tests to evade a gate.

16 GiB initial and 4 GiB live storage guards, exact Swift 6.4.2 Linux x86_64, no inherited secrets/proxies, no detached descendant or unowned subprocess, no automatic cleanup. Fail closed on any mismatch; preserve partial raw output and immutable historical evidence. Terminal `R6B_NATIVE_FIXTURE_GATES_PENDING_INDEPENDENT_REVIEW` is only scoped fixture evidence, NOT root P05-A success, R6-C integer closure, R6-D H4 physical closure, official conformance, SDK security or RC1 admission.

## Local preflight and operator execution

From a clean detached tooling worktree at the **R6-B tooling commit** (see PR) and R6-A source worktree as above:

```bash
python3 -B Tools/Qualification/RemoteLinux/p05_fixture_classifier.py
python3 -B Tools/Qualification/RemoteLinux/run_fixture_r6b.py --self-test
python3 -B Tools/Qualification/RemoteLinux/run_fixture_r6b.py --modes debug
```

After successful read-only preflight and exclusive host window:

```bash
nohup python3 -u -B Tools/Qualification/RemoteLinux/run_fixture_r6b.py \
  --execute --host-window-confirmed --staged-pin-reconciliation-confirmed \
  --modes debug --run-dir /workspaces/rc1-p05-fixture-r6b-001 \
  > /workspaces/rc1-p05-fixture-r6b-001.driver.log 2>&1 < /dev/null &
```

Do not replay an executed one-shot run on the same path. Review/debug native raw receipts first. The same code supports a fresh `--modes both` run under an independently approved host window after Debug evidence. Branch is draft, no merge, CI dispatch or release action.

## Local tooling validation

Exact developed Python sources were AST/py_compile checked with Python 3.13, `P05_R6B_EVIDENCE_CONTROLS=20 PASS` and `P05_R6B_CLASSIFIER_CONTROLS=16 PASS`. Git blob identities: launcher `84423763a1878647b712ad958182a64fb99188d4` (SHA-256 `0804cf7d56658bffa455708a2f9663f62e4910258a1fe0cf2f4556b96bf820aa`); classifier `8fcbd1f9aa68093a6cebffce84facfcd9106d792` (SHA-256 `fff6f75225554eae0a281af20724f12f1676fd2cae24940f351b650062e5008d`). These checks do **not** prove actual resolver behavior, fixture binaries, or native test success.
