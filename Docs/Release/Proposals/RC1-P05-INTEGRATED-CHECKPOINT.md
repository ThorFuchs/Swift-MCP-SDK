# P05 — Integrated Native Checkpoint

**INTEGRATED_SOURCE_ONLY / P05-A PREPARED_NOT_RUN / REVIEW_REQUIRED / OPERATOR_REQUIRED.** IC02 D6, S05-T06, S06-T04, S07-T04, W1.1–W1.2 in #23. Not S10 release admission. Exact execution target `158047f166850255c448d783508da2e35d57a4fc`, tree `aa1c4cbc2dee666c2cd37b28f4be6531f52314a6`. Canonical draft PR #22, branch work/rc1-first-integrated-sdk. The runtime checkpoint is separate from the successor qualification-only launcher commit.

## Source integration receipt — 2026-12-09

Fast-forward with expected old ref 2e3e6a31c264c8fc863f2184912fa4ab99c0dc33, force=false, to the exact P04 head. All five compare edges have the previous head as merge base and zero behind; 17 original commits conserved without squash, conflict resolution or rewritten history.

| PR | Head | Ahead from previous |
|---|---|---:|
| #39 | 777d7ea9fe70a08c37a216a29418b3c59434027a | 3 |
| #40 | a1905e676fbf3b13af6ddd9319440c2fc144b0ef | 2 |
| #41 | daa4769389ec41867a12624be1e47edad4a9ab5e | 3 |
| #42 | 5389eb581f55fa38e82da7aab76664bd506edd08 | 3 |
| #43 | 158047f166850255c448d783508da2e35d57a4fc | 6 |

Full recursive Git-tree and compare-path equality: 40 changed paths, 15 additions, zero removals, 766 unchanged entries, +3463/-127 lines. Root manifest blob 3a4882ab85c982aabe83e50fe8886ebf65ecaf5f and lock blob dbe0bb36688da204c052e64f8f7fa569274f97ed unchanged; all frozen reference entries unchanged. 27 provisional dependency pins, including Swift-JSON 1.9.0. PR #22 now 150 commits ahead, 0 behind main. Main remains 68803f5db833d50673750aad40c6f91adeaed371. GitHub automatically recorded #39 merged into the integration branch after fast-forward; #40–43 remain open historical drafts with their original base refs. Their source is already ancestral to #22; no independent admission or acceptance is implied. No main merge, force push, branch deletion, dependency change, CI dispatch or tag.

## P05-A — first integrated native root run

Use the new [Linux launcher](../../../Tools/Qualification/RemoteLinux/run_integrated_checkpoint.py) only from its reviewed qualification branch; target a fresh detached checkout of the exact runtime candidate, not the launcher successor. Reuse existing rc1_diagnostic.py and qualification_support.py, verified by exact Git blob before import. No duplicate transport/runtime, no external host orchestration. Before any execute, operator must confirm exclusive host/toolchain/storage window, official native Ubuntu 24.04 Swift 6.4.2 target (x86_64 or aarch64), actual active build/process status, dependency/network policy, 16 GiB build-volume entry space and 4 GiB live guard across volumes. Two build jobs; fresh external scratch/cache/home/receipts; no automatic deletion or credential forwarding. No claim of network sandboxing.

The following sequence is fixed: exact source/tree/cleanliness and locked graph (27 pins), forced lock resolution, graph/workspace/checkouts audit; Debug root build, 36 named test functions (35 new P01–P03 functions plus the frozen 155-root witness, two functions parameterized with two cases each), compiled test discovery, unfiltered root tests; post-Debug graph audit; the same sequence in Release and post-Release graph audit. Every native subprocess is supervised by existing Linux subreaper/pidfd owner, with disk guard, exit/reason/join and hashed stdout/stderr receipts. Stop at first failed stage, guard, timeout or missing focused marker; preserve failed run directories. Record discovery and raw full logs, including existing warnings/skips. Full classification requires all 36 named witnesses and a Swift Testing aggregate; it does not independently reconcile every discovered test or XCTest/parameter inventory. Independently review full native outputs and actual applicability. A clean launcher completion is ROOT_CHECKPOINT_PENDING_INDEPENDENT_REVIEW, not RC1 GO. A supported OS/toolchain is a necessary host check only, not host admission.

### Operator invocation (read-only first)

From the repository on the authorized host, use the reviewed launcher branch and a new source/run path. The following commands do not dispatch Actions; git fetch/worktree creation is operator work and may require repository access. Do not select --execute until the operator explicitly confirms the window.

```bash
git fetch origin work/rc1-first-integrated-sdk work/rc1-p05-integrated-checkpoint
git worktree add --detach /workspaces/rc1-p05-source 158047f166850255c448d783508da2e35d57a4fc
git worktree add --detach /workspaces/rc1-p05-launcher origin/work/rc1-p05-integrated-checkpoint
python3 -B /workspaces/rc1-p05-launcher/Tools/Qualification/RemoteLinux/run_integrated_checkpoint.py \
  --sdk /workspaces/rc1-p05-source \
  --run-dir /workspaces/rc1-p05-native-001 --arch "$(uname -m)"
```

If and only if admitted, repeat the exact command adding `--execute --host-window-confirmed`. New run directory only; do not overwrite or automatically restart failed work. Preserve all raw receipts locally, then independently review before transfer. Use different run directories for different hosts/attempts. Do not substitute Debian/Swift 6.2 or lower the toolchain/floor.

## Subsequent P05 obligations (separate from root launcher)

- P05-B: exact selected source/lock, independent ExternalConsumer prepare.py with --sdk-revision, actual resolution and audit before/after, separate Debug/Release runs of RC1TypedConsumer, RC1ExternalConsumer, RC1StdioConsumer plus raw verifier, RC1ExtensionConsumer and protected HTTPS/OAuth with updated authority/H5 JSON/SSE controls. Build and exercise RC1MinimalHTTPConsumer against authorized synthetic local listener. The multi-target fixture is not proof of minimal product graph isolation. Use native receipt and P04 runbook. Do not run external tools against real services or credentials.
- P05-C: official frozen MCP referee using existing Scripts/conformance.sh and Tools/Conformance/run.mjs, exact inputs and authorized host. Historical 69 mandatory (warnings retained), 7 Skills, 9 Tasks success + 1 upstream skip, six optional OAuth failures and runner HOLD remain historical, not transferred. Preserve all actual outputs and formal HOLD/exit; no expectation manipulation.
- P05-D: exact macOS and Ubuntu ARM64/x86_64 native matrices, separately admitted actual minimum OS and physical iOS/iPadOS device witnesses; IC03 physical response-head/static-write observation, D6 aggregate/lifetime combination, historical TLS drain residual; CA08/09 MF1/MF2 and AI1/AI2 interface feasibility. No inferred device/physical I/O evidence. P05 is provisional-graph development qualification; repeat relevant full matrix on final shipping graph after IC04 Swift-JSON 1.11.0 and IC07 official security/dependency admission. Compiler API freeze, final versioned consumer, licenses/SBOM, independent release decision remain open.

## Executed local evidence

Local environment: Debian 13 x86_64, Swift 6.2.1, Python 3.13.5, Git 2.47.3. No native 6.4.2 checkout, build, SwiftPM resolution of SDK, remote runner reservation or actual conformance executed. Host-check returns 1/HOLD (Ubuntu and toolchain mismatch). Supported native SDK tests NOT_RUN. Host receipt SHA-256 0be9f2067da4fa15d90cf3a10bba112fdda67c47746c9ebd05f6d2cd97aa9e32.

Re-executed P04 exact six source/harness blobs (verified via git hash-object), using same commands from the P04 contract: 26 unoptimized + 26 optimized CatalogWalkBudget checks and 21 actual disposable Git identity CLI checks = 73 scoped PASS. All three logs reproduce earlier SHA-256: catalog c7e9fde4f207439f88a4711587a5404e915b934bdd1b89089e20922f6902ff4c (each), identity 19416556c890c1f85bdd1ff98f1073bfc8ffbd772160b5c6df0b7dd52e76dfdc. First shell identity batch stopped before execution; Python exact comparison confirmed all six hashes and the independent rerun succeeded. No native SDK claim.

Launcher blob e635c057266a001bca388a75256df08cd0b08917, SHA-256 12f057b9e754f5a48f556d934b0792fc3fbf4d0378642c59c85285aa8791337b. Python --self-test exit 0: P05_FOCUS_CLASSIFIER_CHECKS=13 PASS; FUNCTIONS=36; MINIMUM_CASES=38 (log SHA-256 8071623e73027c0836fc009063e6987e4fd00382b4ad012116bc3cc181880dfe). Synthetic dependency-free Swift 6.2 test package generated with these 36 names and trivial expectations, two two-case parameters. Actual swift test filtered run passed; classifier accepted 36 markers and required cases. Original discovery command using --no-parallel --list-tests returned 64 (unknown option --no-parallel in list; stderr SHA-256 00eef2e0301df8b9577bb2dd0b6328576d2f0673023fe474e3c3bec48a2f84a9). Corrected to swift test --package-path <fixture> --jobs 2 -c debug --disable-automatic-resolution list --skip-build; exit 0, 36 unique specifiers, SHA-256 dc30806d0240f9b44241b67e5ae553715699d50f0ebbdab37d4cfc9a8a10493a. Actual unfiltered swift test --package-path <fixture> --jobs 2 -c debug --disable-automatic-resolution --no-parallel --skip-build exit 0, classifier accepted. Focus stdout f3531639e7d7931568bd5d1b5e0589d132e772bf0297541e34df43ffe9f0a0f9; full stdout fada5edeb17e98621e21393a49fc87bc721826dfef8994a37f235920616f8433. These are synthetic Swift CLI/receipt-format witnesses, not SDK tests. No real native launcher execute path exercised. Exact corrected source readback; initial blob retained by its Git identity.

P05-A native execution remains OPERATOR_REQUIRED. No source or dependency correction inferred from unsupported host. Proceed with actual authorized native build/test and preserve RED before minimal owner-local fixes. All release and review gates remain HOLD.
