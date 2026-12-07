# Swift MCP SDK — RC1 Sprint Plan

> Historical preparation snapshot: see [current integration and custody status](../Migration/FirstIntegration/ASSURANCE-CONSOLIDATION.md) before using its status or sequencing statements.

**Status:** S00 RATIFIED · S01 ACTIVE · gate-specific entry criteria apply
**Snapshot:** 2026-12-04  
**Companion:** [RC1 Backward Roadmap](RC1-BACKWARD-ROADMAP.md)

Sprints are evidence-bounded work packets, not calendar estimates. No duration or delivery date is inferred. A sprint is not complete because code is written: its exit criteria must be met on the exact source identity and reviewed.

## 1. Sprint board

| Sprint | Workstream | Primary outputs | Status / exit |
|---|---|---|---|
| S00 | Control Tower and Codex enablement | Roadmap, sprint plan, `Agents-App.md`, `AGENTS.md`, README index | Accepted via [PR #9](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/9) at `2664f20afa89a0623ff6e7f8166821321d8b0471` |
| S01 | U00-B.2/B.3 + U01 | Native evidence custody, preservation admission, Swift 6.4.2 scaffold receipts | Active under [Issue #10](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/10). [T01](S01/EVIDENCE-CUSTODY-INVENTORY.md) awaits independent review. T02 custody and U01 native admission are pending. |
| S02 | U02 | Reviewed FloorProbe, actual platform consumers, admitted dependency/distribution decision | Partial; resolution-only graphs exist |
| S03 | Core donor closure | A2.2b/c/d, A2.3 and Core #30 gates closed | In progress; multiple gates pending |
| S04 | HTTP donor closure | H3/H4/H5 and HTTP #14 gates closed | In progress; multiple gates pending |
| S05 | U03 Core transplant | Byte-conserved Core source/tests/resources in SDK | Blocked on S01–S03 |
| S06 | U04 HTTP transplant | Four HTTP products integrated on exact admitted graph | Blocked on S01–S05 |
| S07 | U05 MCPInProcess | Production contract, implementation, RED/GREEN and consumer proof | Blocked on Core integration |
| S08 | U06 deployment matrix | Profiles A/B/C/D qualified on combined tree | Blocked on S05–S07 |
| S09 | U07 reconciliation | Final donor delta/ownership/API/dependency/docs reconciliation | Blocked on S08 |
| S10 | U08 RC1 | Exact-tree release evidence and independent Go/No-Go packet | Blocked on S01–S09 |

## 2. Execution packets

### S00 — Control Tower and Codex enablement

**Goal:** make the agreed SDK release plan discoverable and executable without altering donor code or the existing U00–U02 stack.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S00-T01 | Add RC1 backward roadmap and gate baseline | CODEX_READY | Exact source refs, status snapshot and U00–U08 mapping reviewed |
| S00-T02 | Add this sprint plan and dependency order | CODEX_READY | Every sprint has entry/exit criteria and a status |
| S00-T03 | Add `Agents-App.md` and root `AGENTS.md` loader | CODEX_READY | Codex entry point and safety/approval contract present |
| S00-T04 | Add README navigation links | CODEX_READY | Roadmap, sprint plan and agent contract discoverable |
| S00-T05 | Open a docs-only draft PR | CODEX_READY / REVIEW_REQUIRED | PR targets main; no U00–U02 PR is merged or rewritten |

**Exit:** documentation PR reviewed and accepted. No runtime source, manifest, dependency or workflow change.

### S01 — Preservation and scaffold admission (U00/U01)

**Entry:** U00-A inventories and U00-B.1 scoped Git-custody PASS are available; the remaining U00-B holds are explicit.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S01-T01 | Build an evidence-custody inventory for Core and HTTP: gate, exact SHA/tree, archive name, recorded hash/size, source link and custody state | CODEX_READY | Complete inventory; missing artifacts explicitly marked |
| S01-T02 | Re-open and independently hash the actual native archives/raw evidence from the maintainer-selected private storage; retain failed/RED/HOLD receipts | OPERATOR_REQUIRED | Per-archive hash/size and custody ledger; no credentials copied |
| S01-T03 | Resolve LFS/submodule/local-only scope, physical volume placement and independent off-volume copy or explicit risk decision | OPERATOR_REQUIRED / MAINTAINER_DECISION | U00-B.3 admission receipt |
| S01-T04 | Execute native U01 scaffold acceptance on a fresh exact checkout with Apple Swift 6.4.2: manifest dump, Debug/Release build and checker positive/negative controls | OPERATOR_REQUIRED | Exact SHA/tree, raw logs, all exits and clean-source receipt |
| S01-T05 | Qualify admitted Ubuntu ARM64/x86_64 scaffold lanes and pin the approved runner/toolchain/image policy | OPERATOR_REQUIRED / MAINTAINER_DECISION | Native results and approved CI contract |
| S01-T06 | Review least-privilege runner registration and workflow dispatch for the private SDK repository | MAINTAINER_DECISION | Explicit authorization; no implicit hosted spend |

**Exit:** U00-B overall accepted, U01 native admission accepted, known evidence exclusions recorded, and runner/workflow policy explicitly approved. No source transplant yet.

### S02 — Dependency, distribution and platform feasibility (U02)

**Entry:** S01 complete; use the existing U02.1 R1/R2 receipts without rerunning already accepted resolution legs.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S02-T01 | Review GraphProbe/FloorProbe source and the actual mobile graph R2 classification; preserve transitive `swift-system` 1.9.0 as observed rather than falsely treating it as a declared mobile direct pin | CODEX_READY | Static review and exact direct/transitive policy |
| S02-T02 | Run PA04 mobile cross-link and required current-Mac floor witnesses | OPERATOR_REQUIRED | Product-specific Debug/Release link and artifact/load-command receipts |
| S02-T03 | Qualify actual macOS 15 and applicable iOS/iPadOS 18 minimum-runtime behavior; do not substitute modern-SDK cross-link for runtime evidence | OPERATOR_REQUIRED | Device/runtime-specific receipts |
| S02-T04 | Qualify Ubuntu 24.04 LTS ARM64 and x86_64 native Debug/Release behavior; decide any 26.04 secondary lane | OPERATOR_REQUIRED / MAINTAINER_DECISION | Pinned image/toolchain and actual runtime receipts |
| S02-T05 | Run selective W0 WASI wire/schema feasibility on the exact official Swift.org toolchain/SDK; keep browser work separate | OPERATOR_REQUIRED | Node and WasmKit link/runtime/resource receipts; no blanket Wasm claim |
| S02-T06 | Decide one-package versus multiple SwiftPM manifests within the monorepo based on real versioned consumer isolation | MAINTAINER_DECISION | Accepted distribution ADR/update |
| S02-T07 | Admit the exact upstream-only, version-based dependency graph and fresh versioned external consumers | CODEX_READY + OPERATOR_REQUIRED + REVIEW_REQUIRED | Manifest/lock/checkout identity receipts and independent consumer result |

**Exit:** one reviewed distribution decision, actual resolved graph, no mutable branch/raw revision requirement in the shipping graph, desktop subprocess isolation, and only individually proven platform/product claims. HTTP H3 remains a separate blocker until its official optimized backend link is admitted.

### S03 — Core donor release closure

**Entry:** S01/S02 complete for the applicable work; donor main remains authoritative until each module is cut over.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S03-T01 | Reconcile A2.2b.3c candidate `f40d373efcab14a10b139d84afe080cba208d582` against current Core main; execute real provider/subscription teardown RED/GREEN and remaining abrupt-exit/receiver-failure slice | CODEX_READY + OPERATOR_REQUIRED | Named native traces, real fixture exit/join and zero final owner counters |
| S03-T02 | Close A2.2b.4 aggregate queue/memory/resource bounds without weakening existing budgets | CODEX_READY + OPERATOR_REQUIRED | RED/GREEN, bounds and stress receipts |
| S03-T03 | Close A2.2b.5 physical HTTP-client lifecycle counterpart in coordination with HTTP owner | CODEX_READY + OPERATOR_REQUIRED | Exact HTTP consumer/cancellation/join evidence |
| S03-T04 | Run the prepared A2.2c.2d candidate `055fdb82439b51f251b2bb5873cccadbce1fa78d` with launcher SHA-256 `eb75b7e97ba4b9da3e6122c865b8108adc13b704caba07674d9a44ff17c1edc9`; preserve the exact 101-function inventory and authoritative 505-execution plan | OPERATOR_REQUIRED | Exact source/tree, Debug/Release focused legs, full Debug, raw logs and zero unexpected exits |
| S03-T05 | Resolve the frozen TypeScript-versus-generated-JSON-Schema JSONValue authority/compatibility decision and wider impact before API freeze | MAINTAINER_DECISION | Explicit decision record; no schema/reference change by inference |
| S03-T06 | Complete A2.2d D2–D6: bounded retained catalog/schema state, extension/resource identity, authorization-context lifetime and combined qualification. Re-fetch PR #65 exact head before work (reviewed snapshot: `fca6a5ff790b3683a7ee23e889286bf0dfb2a6d1`) | CODEX_READY + OPERATOR_REQUIRED + REVIEW_REQUIRED | Each finding closed or explicitly accepted as non-goal; PR #65 normal/optimized CI and dedicated external HTTP identity gate pass |
| S03-T07 | Requalify A2.3.6 GREEN3c candidate `51f2b871681d57cd1206d54657872ad00a31734d` unchanged on a fresh workspace; preserve prior archive SHA-256 `eab5107f218c746070c10ba5efec079b74484801ccad70023a844565d9f42021` | OPERATOR_REQUIRED | All 13 legs clean, 85 named PASS, command/tee exits zero, integrity PASS |
| S03-T08 | Close Core #30: public API inventory, DocC, README/SemVer, CHANGELOG/NOTICE/SECURITY, dependency licenses/SBOM and fresh external versioned consumer | CODEX_READY + OPERATOR_REQUIRED + REVIEW_REQUIRED | Exact Core release candidate and reviewer decision |

**Exit:** every Core 1.0 blocker has a scoped accepted result on the final donor candidate; full native Debug/Release and supported Linux matrix pass; API and frozen-authority decisions are explicit. No transplant from a stale standalone branch.

### S04 — HTTP donor release closure

**Entry:** S01/S02 complete; Core candidate and compatibility strategy coordinated.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S04-T01 | Reconcile H1.4 candidate `a4e56a2a79ad9ee3829533cac7902dafb7839110` and CI run `46515207746` with the official upstream SwiftNIO release; preserve the local-revert run as diagnostic only | CODEX_READY + OPERATOR_REQUIRED + MAINTAINER_DECISION | Official no-patch dependency graph and unmasked FIN/RST/TLS evidence |
| S04-T02 | Close H3 using diagnostic candidate `3d9d6e94945fae0729cb70c220e32f46cbeec259` as historical evidence only; qualify official `swift-http-server` optimized server fixture link | CODEX_READY + OPERATOR_REQUIRED | Debug/Release root and both fixture links on exact official versioned graph |
| S04-T03 | Execute H4 from diagnostic candidate `3376d428eaf579da0b70ba900df3e4b8405ecd5b`; prove native head/static-write suspension and implement one cancellable/joined owner only if RED is confirmed | CODEX_READY + OPERATOR_REQUIRED | Actual NIO write held, timeout, exact cancellation/join, no second terminal write and listener recovery |
| S04-T04 | Execute H5.2/H5.3 exact-set gates from reviewed source snapshot `9c87f45f0122f9112e862dc8b300e4c15b0b790b` on the exact native graph; preserve explicit warning/skip semantics | OPERATOR_REQUIRED + REVIEW_REQUIRED | Complete named required/extension receipts and raw referee exits in Debug/Release |
| S04-T05 | Execute H5.4 fresh external versioned consumer from reviewed source snapshot `9c87f45f0122f9112e862dc8b300e4c15b0b790b`: all four HTTP products, TLS verification, OAuth/PKCE, Tools, Resources, Prompts, JSON/SSE and joined lifecycle | CODEX_READY + OPERATOR_REQUIRED | Actual Swift 6.4.2 external package resolution/build/run and unchanged graph |
| S04-T06 | Close HTTP #14: immutable compatible Core dependency, compatibility matrix, DocC/symbol graph, README/changelog/security, license/SBOM and final consumer review | CODEX_READY + OPERATOR_REQUIRED + REVIEW_REQUIRED | Exact HTTP release candidate and reviewer decision |

**Exit:** H3/H4/H5 and #14 accepted on the same official, version-based dependency graph; all required referee scenarios and applicable extensions pass without masked failures; no mutable Core branch dependency remains.

### S05 — Core transplant (U03)

**Entry:** S01–S03 accepted and exact Core donor snapshot/delta set frozen.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S05-T01 | Reconcile all 17 Core source targets, 16 root test targets, 15 public products and two internal targets against U00-A disposition | CODEX_READY | Exact path/blob/mode/resource inventory |
| S05-T02 | Import byte-identical Protocol and shared-format targets/resources/tests | CODEX_READY | Source conservation receipt |
| S05-T03 | Import internal JSON Schema adapter and its frozen fixtures/tests | CODEX_READY | Internal target remains non-public; source/test parity |
| S05-T04 | Import MCPServer and MCPClient with only reviewed manifest/integration adaptations | CODEX_READY | Exact API/source diff and owner approval |
| S05-T05 | Import testing, STDIO, lifecycle, observability, Tasks, Skills, Apps and SQLite targets/tests in dependency order | CODEX_READY | Product registry and test/fixture conservation |
| S05-T06 | Run combined SDK Core Debug/Release, frozen conformance and fresh public consumer on the exact integrated tree | OPERATOR_REQUIRED + REVIEW_REQUIRED | Exact-tree native evidence and API parity review |

**Exit:** all Core products/targets and evidence are conserved; adaptations are explicit and reviewed; no duplicate engine or unreviewed API change; integrated Core tree is qualified.

### S06 — HTTP transplant (U04)

**Entry:** S04 accepted and S05 provides the immutable compatible Core baseline.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S06-T01 | Reconcile all four HTTP products/targets, tests, fixtures, examples, docs and NOTICE against U00-A maps | CODEX_READY | Exact source/resource inventory |
| S06-T02 | Import HTTP transport, HTTP client, HTTP authorization and client authorization in dependency order | CODEX_READY | No duplicate Core engine; dependency direction preserved |
| S06-T03 | Replace donor branch dependency with the approved in-repository Core edge or admitted immutable package edge | CODEX_READY + MAINTAINER_DECISION | No mutable branch dependency; exact resolved graph |
| S06-T04 | Run complete HTTP SDK/fixture/referee/external-consumer matrix on the combined tree | OPERATOR_REQUIRED + REVIEW_REQUIRED | Exact combined-tree Debug/Release, Linux and applicable platform receipts |

**Exit:** all four HTTP products work against the same admitted Core graph; H3/H4/H5 behavior and ownership contracts remain green after transplant.

### S07 — Production MCPInProcess (U05)

**Entry:** Core and HTTP integration boundaries are stable; public contract reviewed before implementation.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S07-T01 | Write minimal production contract: trust/principal, origin/session, request IDs, errors, terminal response and lifecycle | CODEX_READY + MAINTAINER_DECISION | Accepted contract and threat/ownership review |
| S07-T02 | Add test-first direct-dispatch RED/GREEN without routing through HTTP or subprocess | CODEX_READY | Named public-path tests and exact failure/fix evidence |
| S07-T03 | Implement bounded backpressure, cancellation, per-session shutdown and joined ownership using existing Core semantics | CODEX_READY | Native tests, no cross-origin/global shutdown |
| S07-T04 | Add independent consumer and compare behavior with equivalent remote/HTTP operations where applicable | CODEX_READY + OPERATOR_REQUIRED | External consumer and semantic parity report |

**Exit:** the 20th product is a distinct production transport with explicit trust, lifecycle and resource ownership; no dependency on `MCPServerTesting`.

### S08 — Deployment profiles A/B/C/D (U06)

**Entry:** S05–S07 complete on one exact combined tree and graph.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S08-T01 | Qualify Profile A dedicated server on macOS and Ubuntu ARM64/x86_64 | OPERATOR_REQUIRED | Native Debug/Release and runtime/referee receipts |
| S08-T02 | Qualify Profile B remote client on supported macOS/iOS/Linux combinations | OPERATOR_REQUIRED | HTTPS/OAuth and actual minimum-runtime consumer receipts |
| S08-T03 | Qualify Profile C direct in-process and real HTTP loopback separately | CODEX_READY + OPERATOR_REQUIRED | Distinct trust/correlation/cancellation/backpressure evidence |
| S08-T04 | Qualify Profile D on real iOS/iPadOS devices: foreground session, LAN consent, authorization, background transition, shutdown and recovery | OPERATOR_REQUIRED | Device logs and lifecycle receipts |
| S08-T05 | Verify actual macOS 15 and iOS/iPadOS 18 minimum-runtime behavior; do not infer from modern SDK cross-link | OPERATOR_REQUIRED | Runtime-specific evidence and explicit exclusions |

**Exit:** every claimed product/platform combination is admitted; all four required profiles pass; no unsupported daemon, background SSE, Intel Mac or browser claim.

### S09 — Donor reconciliation and release documentation (U07)

**Entry:** S08 complete.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S09-T01 | Recompare final SDK tree against donor snapshots and every accepted delta/branch disposition | CODEX_READY | Machine-readable reconciliation, no unclassified path |
| S09-T02 | Verify ownership handover and no duplicate donor development | CODEX_READY + REVIEW_REQUIRED | Module owner map and closure decision |
| S09-T03 | Freeze public symbol inventory, DocC, README, examples, SemVer and changelog | CODEX_READY + REVIEW_REQUIRED | API compatibility and documentation review |
| S09-T04 | Complete security, license/NOTICE, third-party inventory and SBOM | CODEX_READY + REVIEW_REQUIRED | Supply-chain/security review |
| S09-T05 | Prepare Developer Kit R01–R16 evidence separately from runtime SDK | CODEX_READY + OPERATOR_REQUIRED | Independent kit acceptance; no SDK runtime dependency |

**Exit:** exact source/dependency ownership and all documentation/supply-chain decisions are reconciled; no donor delta is silently omitted or duplicated.

### S10 — RC1 admission (U08)

**Entry:** S01–S09 accepted.

| Task | Action | Execution class | Exit evidence |
|---|---|---|---|
| S10-T01 | Freeze exact final commit/tree and resolved dependency graph | CODEX_READY + REVIEW_REQUIRED | Immutable source/graph manifest |
| S10-T02 | Run complete native Debug/Release, platform, referee, fixture and external consumer matrix on that exact identity | OPERATOR_REQUIRED | Full raw evidence and clean integrity checks |
| S10-T03 | Independent review of API, protocol, lifecycle, security, license/SBOM and all warnings/skips | REVIEW_REQUIRED | Signed/reviewed Go/No-Go matrix |
| S10-T04 | Present RC1 decision to maintainer; do not tag or publish automatically | MAINTAINER_DECISION | Explicit maintainer authorization |

**Exit:** written RC1 GO for the exact commit/tree and evidence set. Without that decision, disposition remains HOLD.

## 3. Parallelization and runner policy

- Static source review, documentation, inventory reconciliation and test/launcher preparation can proceed in parallel where file ownership is disjoint.
- Core and HTTP donor analysis can proceed in parallel; shared API/manifest work must be coordinated.
- Heavy native Mac Studio qualification is serialized across Core and HTTP. Never start overlapping heavy builds on the same physical host.
- The MacBook Core and HTTP runner labels have historically referred to separate runner services on the same physical MacBook; treat them as one physical resource until verified otherwise.
- Do not use hosted runners or start self-hosted workflows merely because a PR exists. Confirm runner admission, budget, labels, permissions and explicit dispatch authorization.
- Recheck actual disk headroom and active processes before native runs. Preserve all failed workspaces and evidence; no automatic cleanup.

## 4. Codex execution policy and task handoff

The root `AGENTS.md` loads `Agents-App.md`. Codex should:

1. Read the RC1 backward roadmap, this sprint plan and relevant ADR/issue/PR/evidence before modifying files.
2. Re-discover all branches and open PRs in the relevant repository; do not assume main is the only active source.
3. Work one task packet at a time in a dedicated branch/worktree. Do not combine unrelated sprint tasks.
4. Classify each task as `CODEX_READY`, `OPERATOR_REQUIRED`, `MAINTAINER_DECISION`, `REVIEW_REQUIRED` or `BLOCKED`.
5. Implement only the accepted scope. For a defect, preserve the native RED and add/retain the failing regression before the minimal production fix.
6. Run only checks supported by the actual environment; distinguish static/synthetic checks from SwiftPM resolution, compile, link, runtime and device qualification.
7. Return exact commit/tree, changed paths, commands, test names/results, dependency integrity, evidence archive hash, open risks and the next dependency-ready task.
8. Open a draft PR for review when authorized by the task. Never merge, tag, publish, change visibility or credentials without explicit maintainer approval.

Codex must not claim that a task is complete because code was generated, a script parsed, a synthetic stub passed or a different commit was green. Operator/device/native evidence and independent review remain explicit handoffs.

## 5. Living execution queue

The ratified work packages refine this plan, not a parallel hierarchy. Refresh exact refs and evidence after material changes. Routine work continues under [Issue #12](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12); milestone and protected-action boundaries remain explicit.

| Priority | Current dependency-ready work | Status and boundary |
|---|---|---|
| 1 | [Wave 1: RC1 Core Closure, #23](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23), W1.1: complete shutdown review and independently verify original conformance evidence. | ACTIVE. [PR #22](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/22) remains draft. Direct registry and distinct-error evidence and strengthened two-profile archive verification are ready for review. Deterministic deadline tests and test-cleanup refinements have executed on the authorized development host; exact scopes and retained failures are in the native execution receipt. Preserve the original TLS deadline failure and runner HOLD; shutdown admission remains held pending SD-F03 disposition. |
| 2 | W1.2–W1.3: advance deployment-profile, external-consumer, security, dependency, documentation and release qualification from exact reviewed candidates; see the [qualification working receipt](../Migration/FirstIntegration/RC1-QUALIFICATION-ACCELERATION.md). | ACTIVE where dependencies and host authority permit. The revision-pinned external consumer passed the narrow development-host Debug/Release matrix; the [native receipt](../Migration/FirstIntegration/RC1-NATIVE-EXECUTION.md) and [profile ledger](PRODUCT-READINESS.md#deployment-profile-gate-ledger) identify exact scope and remaining hosts. Root development-host Debug/Release builds do not admit minimum OS, device or Linux runtimes. All four profiles and release gates remain applicable. |
| 3 | [Wave 2: Full Tasks Extension, #24](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/24). | QUEUED after the Wave 1 Control Tower milestone; safe read-only preparation allowed. Full Tasks admission is not an extra RC1 prerequisite. The upstream notification scenario remains skipped and not admitted. |
| 4 | [Wave 3: Advanced Authorization, #25](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/25). | QUEUED after the Wave 2 milestone. OAuth A1–A5 remain in RC1; A6 is deferred beyond RC1. Any selected A6 inclusion before 1.0 requires a separate Control Tower decision. |

### Historical pre-M01 queue (retained for provenance)

The following was the queue at the earlier preparation snapshot, not the current implementation state. `PREPARED_NOT_RUN` in that snapshot meant operator execution or decision remained pending.

| Priority | Task and next action | Status and boundary |
|---|---|---|
| 1 | S01-T01 admitted metadata | Successor `4b5ca6e24b51b7f24ae127f541594ffc10ae5a26`, tree `073a71e94e2d4e4c20c02116310aafe10716ee84`, passed independent metadata review and received maintainer admission with #15 in the Codex session. [Admission note](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12#issuecomment-7440117429). |
| 2 | S01-T02 private evidence rehash | [Verifier successor #17](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/17) contains the consolidated 135-ID coverage plan and bounded first wave. The first-wave preservation root and mappings are confirmed, but the root was unavailable on the host. Resume after availability is restored. |
| 3 | S01-T03/T04/T05/T06 and M01 review | [Operator successor #19](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/19) prepares the decision and exact historical scaffold run. U00-B.3 precedes native U01. Host scope, Ubuntu lanes and runner policy are pending. |
| 4 | S02-T01 static review and receipt controls | [FloorProbe review](S02/S02-T01-FLOOR-PROBE-REVIEW.md) and exact Mach-O/lock receipt checker prepared. PA04/PA05 native execution remains gated. |
| 5 | M02 sequencing decision and M03 read-only preparation | Carry forward the accepted feasibility/final versioned graph sequencing. Keep official H3 open and use the [early H3.1 request packet](S02/H3-EARLY-DIAGNOSTIC-PACKET.md) only if it becomes a controlling blocker. Review the [Core real-teardown preflight](S03/S03-T01-TEARDOWN-PREFLIGHT.md), then refresh exact donor candidates and receipts. |

Refresh live refs, receipts and the queue after an admission or material evidence change. Select a dependency-ready task within the [standing execution mandate](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12). Batch routine handoffs for M01–M06 and stop the dependent lane at a protected action or genuine prerequisite.

### Wave 1 security and consumer increment

The [scoped decision ledger](../Migration/FirstIntegration/RC1-SCOPED-ADMISSION.md), [SEC01 source and advisory review](RC1-SECURITY-CLOSURE.md), and [independent consumer receipt](../Migration/FirstIntegration/RC1-CONSUMER-EXPANSION.md) extend the existing Wave 1 queue. STDIO Debug/Release is evidenced on the development host; Linux/minimum runtime remain open. The HTTPS/OAuth fixture has separate qualification status. Security and HTTP shutdown remain HOLD pending explicit decisions. Waves 2 and 3 remain queued. This does not establish a parallel roadmap.
