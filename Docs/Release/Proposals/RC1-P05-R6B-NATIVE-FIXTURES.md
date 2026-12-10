# P05-R6B — Native STDIO/Example fixture qualification

**SOURCE_TOOLING_PREPARED / 57_LOCAL_SYNTHETIC_CONTROLS_DESIGNED_NOT_NATIVE / NATIVE_FIXTURE_BUILD_NOT_RUN / REVIEW_REQUIRED / RC1_HOLD.** Stacked on R6-A PR #51. Historical R5 Run 007 on Swift 6.4.2 Ubuntu 24.04 x86_64: 21 full-suite target run aggregates, 853 reported test functions, 70 issues across 33 failing functions, debug MRTR and 36/38 focused contracts GREEN. Four native fixture target groups account for 29 failed functions and 34 issues; missing `MCP_STDIO_FIXTURE` and `MCP_EXAMPLE_STDIO` are evidenced by exact test guards. The remaining sampling, integer wire, and H4 defects are **not** waived by this gate.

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

Exact developed Python sources were AST/py_compile checked with Python 3.13, `P05_R6B_EVIDENCE_CONTROLS=41 PASS` and `P05_R6B_CLASSIFIER_CONTROLS=16 PASS`. Git blob identities: launcher `84423763a1878647b712ad958182a64fb99188d4` (SHA-256 `0804cf7d56658bffa455708a2f9663f62e4910258a1fe0cf2f4556b96bf820aa`); classifier `8fcbd1f9aa68093a6cebffce84facfcd9106d792` (SHA-256 `fff6f75225554eae0a281af20724f12f1676fd2cae24940f351b650062e5008d`). These checks do **not** prove actual resolver behavior, fixture binaries, or native test success.

## R6B-R1 read-only preflight link correction (2026-12-10)

The operator ran the original R6B launcher on the approved Codespace; standalone classifier 16 PASS, evidence self-test 20 PASS, integrated classifier 13 PASS, then preflight stopped before any output run directory was created with `HOLD: RuntimeError Run 006 historical evidence link mismatch`. The original R6-B source accidentally called `r5.validate_run006_link()` on `/workspaces/rc1-p05-native-007/preflight.json` instead of `/workspaces/rc1-p05-native-006/preflight.json`. This was a tooling linkage error, not evidence that the historical receipts changed, nor a dependency or SDK failure. Do not waive it.

Corrective source commit `5ba360d19ff6298992913c947c6347362b9fa9f0` updates **only** `run_fixture_r6b.py`, Git blob `5658c714ec163f0e644757cc1e7e781156d950dd`, +41/-2. Pass the original Run 006 preflight to its existing immutable validator and separately validate Run 007's recorded R4-to-R5 `sdk/tree/prior_sdk/prior_tree`, 27-pin audit result, all four historical receipt/driver dictionaries for Runs 003-006, scratch/cache paths, and explicit mutable-cache bit. Synthetic positive plus a negative mutation of each of the 12 link fields adds 13 checks (33 evidence self-tests in total; classifer remains 16). Read-only preflight on the native Codespace **NOT_RUN for corrected source**, so do not mark R6-B GREEN from these checks alone. SHA-256 snapshots and historical run worktrees remain unchanged; no fixture build, staged graph, or root test was attempted.

The approved operator may update **only the clean detached R6-B tooling worktree** to the successor PR head, re-run `--self-test`, then repeat read-only `--modes debug`. Expected `P05_R6B_EVIDENCE_CONTROLS=33 PASS` and `READY_TO_ATTEMPT_NOT_QUALIFIED`. Never alter Run 006/007 preflight/summary files to make a validator accept. If preflight still fails, preserve the error and inspect the exact checked field; do not start native execution.

## R6B-R2 local filesystem packageRef naming correction (2026-12-10)

Run 002 retained at `/workspaces/rc1-p05-fixture-r6b-002` (source `0c40802167c9540ccca3a1be58730e50bb844e10`): `fixture-staged-resolve` 0/completed/JOINED, `fixture-graph` 0/completed/JOINED, staged lock `IDENTICAL_27_REMOTE_PINS`; terminal `HOLD` on `unexpected local workspace entry`, `historical_receipts_unchanged=true`. No fixture build or native test was attempted. Exact operator read-only workspace ref for the local SDK was `{"identity":"rc1-p05-source-r6a-fixtures","kind":"fileSystem","location":"/workspaces/rc1-p05-source-r6a-fixtures","name":"rc1-p05-source-r6a-fixtures"}`. The graph node separately reports `{"identity":"rc1-p05-source-r6a-fixtures","name":"Swift-MCP-SDK","url":"/workspaces/rc1-p05-source-r6a-fixtures"}`.

Root cause: auditor applied manifest name `Swift-MCP-SDK` to **both** graph node and workspace fileSystem `packageRef.name`, but in SwiftPM 6.4.2 the latter uses the actual local checkout basename, consistent with the earlier separately qualified SEC04 filesystem-identity correction. R2 corrective code commit `a23759e0894e3e9d000f9a6f521e3998fb8fb4d9`, tree `f56a179f4552bdbac86aa147fb8f1927cdcc34ef`, file blob `366ea49f0df8bfa34b260044759429ba37edc969`, updates only the R6-B qualification script. New `local_sdk_identity` restricts canonical basename syntax. `validate_local_workspace_entry` demands exact `identity`, `kind=fileSystem`, `name=sdk.name`, literal absolute source path and canonical resolution, and no unknown fields. Graph `node.name=Swift-MCP-SDK` remains mandatory; all 27 remote URL/version/revision/checkouts, lock and existing historical evidence checks remain unchanged. No SDK production/test/manifest/lock or retained run changes.

Isolated Python 3.13 tests on an actual temporary local SDK directory: one positive reproducing the provided SwiftPM ref and seven negative cases (manifest-name mistaken for filesystem name, identity mismatch, wrong kind, wrong parent/relative path, unexpected extra property, symlink alternate path): 8/8 PASS. These tests are scoped helper checks, not full native SDK audit. R2 code self-tests now specify 41 Evidence +16 Fixture Classifier +13 original Focus Classifier controls; **actual native Codespace preflight and re-audit remain to be executed**. Preserve Run 002 and its stdout/receipts. Prefer a read-only re-audit of its `fixture-graph.stdout` and `scratch/fixture/workspace-state.json` against unchanged root pins and current clean remote checkouts before starting fresh Run 003. Never overwrite Run 002 Driver or mutate original local workspace ref merely to get a pass.

Native R6-B Stage 1 is still HOLD pending the independent re-audit; the already observed successful `IDENTICAL_27_REMOTE_PINS` stage is not a full graph/source checkout qualification. No merge/CI dispatch/release admission.

## R6B-R2 follow-up: archived Run 002 read-only graph re-audit

A dedicated tool `Tools/Qualification/RemoteLinux/reaudit_fixture_r6b_run002.py` was added at commit `796d37be8c70cf628036448cdc44f8eed1270fe8`, exact blob `19dc396fac9a17bd364cdfcd42c35e7e66cdfcdd`, SHA-256 `b48607c2962374b2e51a492f0c443a19d8c41e196265f07dcb3ea56ba92580c8`. Python 3.13 AST/py_compile PASS; exact Git blob cross-checked against the local source file. Native Codespace execution NOT_RUN.

The script refuses a different R2 source blob or mismatched exact R6-A source/tree/root lock. It opens only Run 002, verifies the retained HOLD summary, both actual process receipt command/exit/cleanup/log SHA values, staged manifest and Swift source bytes against exact R6-A, staged 27-pin lock equality, actual Run 002 graph and workspace state, and the 27 remote checkout revisions/clean status. It rechecks SHA-256 of archived receipts and driver before/after. It does **not** resolve/build/test, create a Run 003 directory or change historical files. A positive `READ_ONLY_R6B002_GRAPH_AUDIT_PENDING_INDEPENDENT_REVIEW` only recovers the original graph observation; it does not retroactively change Run 002's terminal HOLD or qualify native fixtures. Any divergence remains HOLD.

Operator workflow, on the same Codespace with the R2 tooling worktree clean: update only tooling to new PR head, run `python3 -B Tools/Qualification/RemoteLinux/run_fixture_r6b.py --self-test` expecting 41 evidence checks, then `python3 -B Tools/Qualification/RemoteLinux/reaudit_fixture_r6b_run002.py`. Repeat read-only `run_fixture_r6b.py --modes debug --run-dir /workspaces/rc1-p05-fixture-r6b-003` and only after positive results and explicit host opt-ins execute the exact command using the fresh `-003` run and driver log. Preserve Runs 001 and 002 without replay/overwrite.

The re-audit script was tightened in successor commit `81d4e081ce521e7f265236e1bf9ee8253178ea9b`: only the StdioFixture package had been staged before Run 002 HOLD. Unreached Example package files must not be required by the read-only archive watch. The exact final script blob is `19dc396fac9a17bd364cdfcd42c35e7e66cdfcdd`; Python 3.13 parse and compilation checked locally. Operator native read-only re-audit remains NOT_RUN.
