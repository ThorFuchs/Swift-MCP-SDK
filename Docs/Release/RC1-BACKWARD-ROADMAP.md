# Swift MCP SDK — RC1 Backward Roadmap

> **Current ratification, 2026-12-07:** [Wave 1](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23) is active; [Wave 2](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/24) and [Wave 3](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/25) are queued subject to their milestone boundaries. These refine this roadmap and the [living execution queue](RC1-SPRINT-PLAN.md#5-living-execution-queue); the snapshot below is historical where status or sequencing has since changed. OAuth A1–A5 remain in RC1; A6 is deferred beyond RC1. Full Tasks Extension admission is a Wave 2 objective, not an additional RC1 prerequisite. The four deployment profiles and all existing release gates remain in force. No merge or release follows from this ratification.

**Status:** S00 EXECUTION BASELINE RATIFIED · S01 ACTIVE
**Snapshot date:** 2026-12-04  
**Scope:** Unified Swift MCP SDK, donor qualification, integration and RC1  
**Release disposition:** HOLD — no SDK library has been shipped and no RC1/release is authorized.

S00 was ratified on 2026-12-04 and integrated at `2664f20afa89a0623ff6e7f8166821321d8b0471` ([PR #9](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/9)). S01 is active under [Issue #10](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/10). The [S01-T01 inventory and handoff](S01/EVIDENCE-CUSTODY-INVENTORY.md) are ready for independent review. The historical starting-position snapshot and U00–U08 gate criteria below remain the planning baseline.

## 1. Purpose

The backward roadmap turns the already-approved unified-SDK direction and the existing U00–U08 control tower into an executable, evidence-led release plan. It is a coordination and execution baseline, not a new architecture proposal.

The program has four outcomes:

1. Close the remaining preservation, scaffold, dependency and platform admission gates.
2. Finish the release-relevant Core and HTTP donor work on exact, independently qualified source identities.
3. Transplant the accepted donor snapshots and deltas into `Swift-MCP-SDK`, then implement the production `MCPInProcess` product.
4. Qualify the exact combined tree and dependency graph for RC1.

This roadmap does not authorize donor merges, source cutover, public API changes, dependency upgrades, tags, publication or repository visibility changes. Those require the relevant maintainer decision and evidence.

## 2. Governing decisions and source authority

The following immutable U02.1 snapshot contains the current architecture and platform decisions. The references are pinned to commit identities rather than moving branch names:

- [ADR-0001 — Unified SDK](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Architecture/ADR-0001-unified-sdk.md)
- [ADR-0002 — Application Integration and Developer Experience](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Architecture/ADR-0002-application-integration-and-developer-experience.md)
- [ADR-0003 — Consumer API Strategy](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Architecture/ADR-0003-consumer-api-strategy.md)
- [ADR-0004 — Platform Portability and Selective Wasm](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Architecture/ADR-0004-platform-portability.md)
- [Existing U00–U08 control-tower roadmap](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Release/ROADMAP.md)
- [Existing CI qualification contract](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Release/CI-PLAN.md)
- [U02.1 platform feasibility record](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Release/U02.1-PLATFORM-FEASIBILITY.md)

This plan supplements that roadmap; it does not replace U00–U08, amend the ADRs, or silently close any gate.

### 2.1 Immutable working baselines

| Repository | Baseline | Role |
|---|---|---|
| Swift-MCP-SDK | `41ad5f2284b0490edad862dcc907bc588d490865` | Main before this roadmap update; minimal private scaffold repository |
| Swift-MCP-SDK | `fd6b52b6fe1920a2fd1860e69471e5682a072e62` | U02.1 planning/probe snapshot; not merged into main |
| Swift-MCP-Server | `1b44c3c91d9f1ce128401e3ba2679555c11ab700` | Core donor main snapshot |
| Swift-MCP-Server-HTTP | `2cbedd510b15f510c24373ea45ca4fc9cf754cbe` | HTTP donor main snapshot |

The donor main snapshots are audit anchors, not final donor freezes. Before any transplant, refresh all refs, inspect every active branch and open PR, compare the accepted deltas against the exact integrated donor tree, and establish a new immutable source identity.

### 2.2 Product and platform contract

- Preserve all 19 existing public products and module names.
- Add exactly one planned mandatory public product: production `MCPInProcess`. Total planned public products: 20.
- Preserve the two internal donor targets `MCPJSONSchemaAdapter` and `MCPSkillsFormat`; they are not public products.
- Retain the four mandatory RC1 deployment profiles A/B/C/D.
- Swift tools 6.4, Swift language mode 6; initial qualification compiler Apple Swift 6.4.2.
- macOS 15+ and iOS/iPadOS 18+ where the product applies; Ubuntu ARM64 and x86_64.
- STDIO remains macOS/Linux only. Do not lower or patch the `swift-subprocess` iOS 99.0 declaration; prove mobile dependency isolation.
- Mobile HTTP server operation is foreground/session-bound. No permanent daemon or guaranteed background SSE.
- Direct in-process dispatch is distinct from HTTP loopback and from the existing testing-only loopback transport.
- Selective WASI is an explicit feasibility/product decision, not a fifth mandatory native RC1 profile. Browser hosting remains separate.
- Use official, version-based upstream dependencies in the distributed package. No permanent fork, local patch, branch or raw revision requirement.

The product registry remains `PLANNED_NOT_ADVERTISED` until the relevant product and release gates are accepted.

## 3. Verified starting position (2026-12-04 snapshot)

### 3.1 New SDK repository

Main is still the initial minimal repository: three root entries and no SDK library targets. The U00/U01/U02 work is represented by a sequence of open draft PRs and review branches, not by merged main history. The U02.1 probe branch is a diagnostic preparation/evidence line, not a production SDK implementation.

- U00-A: static reverse-architecture and path mapping completed; review/admission remains distinct from byte custody.
- U00-B.1: donor Git mirror/bundle/empty-restore return was reviewed as scoped Git-custody PASS. The return archive SHA-256 is `22fd1c450a65d462e0c7ef6814215319406a7f8857ca3fb8b793718d1bab724b`. The reviewer could not independently rehash the retained bundle bytes or verify the physical volume path from the metadata-only return.
- U00-B.2: native evidence custody remains pending.
- U00-B.3: overall preservation admission remains HOLD pending evidence custody, known exclusions and off-volume/physical custody decision.
- U01: scaffold implemented on a review branch; native Swift 6.4.2 admission and authorized runner/CI setup are NOT_RUN.
- U02.1: full and wire graph probes passed resolution-only gates. Mobile R2 passed resolution-only: eight direct requirements exact, 25/25 versioned clean checkouts, 100/100 source inventory entries; no subprocess or SQLite in the mobile graph. Return SHA-256 `e6494b250e44369dce8fa6adedb8f0db8abbc0a7b47f7faf20af28f10ef5c3c4`.
- U02 is not admitted: no native source compile, link, minimum-OS runtime, HTTP runtime, WASI runtime or final versioned external SDK consumer has been established. PA04 floor review/cross-link and the remaining platform witnesses are next.

### 3.2 Core donor

Core main `1b44c3c9` has a successful post-merge CI run ([46193913838](https://github.com/ThorFuchs/Swift-MCP-Server/actions/runs/46193913838)). A2.2b.2 is integrated and its scoped native, normal/optimized and external HTTP qualification was accepted (3,414 cumulative accepted Core executions in the reviewed receipt). This is a qualified foundation, not a release freeze.

Open or not yet fully admitted work includes:

- A2.2b.3c real server teardown: test-first candidate exists; native execution was recorded NOT_RUN.
- A2.2b.4 aggregate I/O/queue/resource bounds and A2.2b.5 physical HTTP-client lifecycle counterpart: retain as separate gates until their exact acceptance evidence is reviewed.
- A2.2c.2d MRTR/sampling: R2 native RED was accepted; a three-increment GREEN candidate and Power Wave launcher were prepared. Native GREEN execution and the explicit TypeScript-vs-generated-JSON-Schema JSONValue authority decision remain open.
- A2.2d retained-state/identity: PR #65 has scoped native GREEN evidence (848/848 in its full native matrix; 942/942 cumulative with prior scoped runs). Its required PR CI did not pass, the dedicated external HTTP identity witness and latest-base combined qualification remain open, and D2–D6 remain to be resolved.
- A2.3.6 Skills GREEN3c: all 85 functional receipts were present and passing, but one command exited nonzero with Xcode build database/disk and build-service diagnostics. Formal decision is infrastructure HOLD; rerun the unchanged exact candidate cleanly.
- Core #30: public API freeze, DocC, README/SemVer, license/attribution, release checklist and fresh external consumer remain release gates.

See [Core issue #29](https://github.com/ThorFuchs/Swift-MCP-Server/issues/29) and [Core issue #30](https://github.com/ThorFuchs/Swift-MCP-Server/issues/30). No open branch is automatically accepted for transplant.

#### 3.2.1 Exact active Core candidate anchors

These are diagnostic/qualification candidates, not approved transplant snapshots:

| Gate | Exact candidate | Current evidence and constraint |
|---|---|---|
| A2.2b.3c real teardown | `f40d373efcab14a10b139d84afe080cba208d582`, tree `59326aacd57dd3cc47492c4940184db9e0902c50` | Test-first/production candidate on a donor branch; its contract record says native execution NOT_RUN. Reconcile against current main before any execution or adoption. |
| A2.2c.2d sampling GREEN | `055fdb82439b51f251b2bb5873cccadbce1fa78d`, tree `60ca68fd44c35ba19d7f077d88a2ac19e2cc5876` | Three-increment GREEN implementation and cancellation control prepared. Native GREEN is NOT_RUN. Prepared Studio launcher SHA-256: `eb75b7e97ba4b9da3e6122c865b8108adc13b704caba07674d9a44ff17c1edc9`. The authoritative audit/launcher expects 505 cumulative executions; preserve its exact inventory rather than recalculating from summary counts. |
| A2.2d D1.2 / PR #65 | `fca6a5ff790b3683a7ee23e889286bf0dfb2a6d1`, tree `791305759913a235aec493b1995ab52e13d2cc8f`. | See live PR #65 for exact current head, tree, CI and external HTTP identity gate. Never copy an abbreviated or unverified identity from a summary. |
| A2.3.6 GREEN3c | `51f2b871681d57cd1206d54657872ad00a31734d`, tree `c3fc9bb0343db57037afe6dc232ffcea3558eb11` | 85/85 functional test receipts were observed, but one command failed with build database/build-service diagnostics. Accepted disposition is infrastructure HOLD, not formal GREEN. Preserve archive SHA-256 `eab5107f218c746070c10ba5efec079b74484801ccad70023a844565d9f42021` and rerun the unchanged candidate in a fresh workspace. |

Re-fetch all branch/PR heads and exact trees at task start. The snapshot above is a planning anchor, not permission to run a stale candidate.

### 3.3 HTTP donor

HTTP main `2cbedd51` has successful main CI ([45628707858](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/actions/runs/45628707858)). H1/H2 are integrated. The H1.4 conservative cancellation branch has a successful four-job CI run ([46515207746](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/actions/runs/46515207746)), including Debug/Release referees, its isolated no-Early-EOF diagnostic lane and Linux ARM64 optimized compile. This lane uses an isolated local SwiftNIO revert; it is not an official no-patch shipping dependency admission.

Remaining gates:

- H3: official `swift-http-server` 0.5.0 optimized macOS server-fixture link failure remains unresolved. The diagnostic PR #21 CI failed; do not adopt the deprecated native backend or an unapproved workaround.
- H4: response-head and static-response write deadlines/cancellation/join. The cooperative pre-write diagnostic is prepared but does not prove actual NIO writer suspension.
- H5: native qualification of the strict server/client referee gates, all four public products' DocC/symbol surfaces and the fresh external TLS/OAuth consumer is incomplete.
- HTTP #14: immutable compatible Core version dependency, compatibility matrix, public API/docs/security/license review and fresh versioned consumer remain open.



#### 3.3.1 Exact active HTTP candidate anchors

These are diagnostic/qualification candidates, not approved transplant snapshots:

| Gate | Exact candidate | Current evidence and constraint |
|---|---|---|
| H1.4 conservative cancellation | `a4e56a2a79ad9ee3829533cac7902dafb7839110`, tree `1566669eb446e851ddd2ee2eca9e40ed4a2de3a2` | Draft PR #29; CI run [46515207746](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/actions/runs/46515207746) passed four jobs. Its no-Early-EOF lane uses an isolated local SwiftNIO revert; it is not official no-patch dependency admission. |
| H3 official server 0.5.0 | `3d9d6e94945fae0729cb70c220e32f46cbeec259`, tree `b1e460d29368ca986f04460bcbac4d04622ff961` | Draft PR #21; optimized macOS server fixture link failed. Do not ship the deprecated native backend or private metadata workaround. |
| H4.1 write-boundary diagnostic | `3376d428eaf579da0b70ba900df3e4b8405ecd5b`, tree `10a6890c9f5fea5d87f76d090e1c930725392436` | Cooperative checkpoint/source audit prepared; native compilation, actual NIO write suspension and production deadline correction remain NOT_RUN. |
| H5 external consumer/public surface | `9c87f45f0122f9112e862dc8b300e4c15b0b790b`, tree `76d5b3cdc15595ffcd610c409cc951ad67a575d2` | H5.2/H5.3/H5.4 source and runner preparation exists. Native exact-set referee and fresh external consumer execution remain pending. |

Re-fetch current PRs and issue comments before running. A successful H1.4 diagnostic job does not close H3, H4, H5 or HTTP #14.

See [HTTP issue #13](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/issues/13), [HTTP issue #14](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/issues/14), [HTTP issue #25](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/issues/25) and [HTTP PR #29](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/29).

## 4. RC1 execution phases

The execution plan preserves U00–U08 as the governing gate model and adds sprint-level execution packets. Sprint numbers are sequence identifiers, not calendar commitments. A sprint is complete only when its exit criteria and evidence are reviewed; a green build on a different commit or graph cannot be carried forward.

| Sprint | U00–U08 mapping | Objective | Initial disposition |
|---|---|---|---|
| S00 | Control Tower | Establish roadmap, sprint plan and Codex execution contract | Accepted via [PR #9](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/9) at `2664f20afa89a0623ff6e7f8166821321d8b0471` |
| S01 | U00 + U01 | Finish evidence custody/preservation admission and native scaffold admission | Blocked on operator evidence and native run |
| S02 | U02 | Admit dependency/distribution graph and platform feasibility | Partial; resolution-only evidence exists |
| S03 | Donor Core closure | Close release-relevant Core audits and Core 1.0 gates | In progress; several exact gates pending |
| S04 | Donor HTTP closure | Close H3/H4/H5 and immutable Core compatibility | In progress; H3/H4/H5 pending |
| S05 | U03 | Transplant exact accepted Core snapshot and tests | Blocked on S03 and entry gates |
| S06 | U04 | Transplant four HTTP products on the admitted combined graph | Blocked on S04/S05 |
| S07 | U05 | Design, implement and qualify production MCPInProcess | Blocked on Core integration |
| S08 | U06 | Qualify deployment profiles A/B/C/D on the combined tree | Blocked on S05–S07 |
| S09 | U07 | Reconcile donor deltas, ownership, APIs, docs and supply chain | Blocked on S08 |
| S10 | U08 | Exact-tree RC1 admission and independent Go/No-Go | Blocked on all prior exits |

### 4.1 Dependency graph

```mermaid
flowchart TD
  S00["S00 Control Tower"] --> S01["S01 Preservation + Scaffold"]
  S01 --> S02["S02 Dependency + Platform Admission"]
  S02 --> C["S03 Core Donor Closure"]
  S02 --> H["S04 HTTP Donor Closure"]
  C --> U03["S05 Core Transplant"]
  U03 --> U04["S06 HTTP Transplant"]
  U04 --> U05["S07 MCPInProcess"]
  U05 --> U06["S08 Deployment Profiles A/B/C/D"]
  U06 --> U07["S09 Donor Reconciliation"]
  U07 --> U08["S10 RC1 Admission"]
  H --> U04
```

Core and HTTP donor analysis may proceed in parallel. Heavy native Studio qualification must remain serialized: do not overlap Core and HTTP heavy jobs on the same physical host. HTTP transplant depends on the admitted Core compatibility anchor and the official HTTP dependency graph.

## 5. Donor cutover and transplant rules

### 5.1 Core — U03

Use the accepted exact Core donor snapshot plus only explicitly admitted deltas. Preserve the existing module/product names and internal target boundaries.

- 15 existing public Core products.
- 17 Core source targets, including the two internal targets.
- 16 Core root test targets.
- Preserve source, tests, fixtures, frozen reference resources, DocC, examples, tools, scripts, license and NOTICE provenance according to the reviewed disposition maps.
- Follow the U00-A import waves: protocol/format; schema adapter; server/client; testing, STDIO, lifecycle and extensions; SQLite-backed Tasks.
- First import is byte-conservation work. Compatibility edits and integration adaptations are separate, reviewable increments.
- Requalify the exact integrated SDK tree; donor qualification is evidence for its exact donor identity only.

### 5.2 HTTP — U04

Import the four existing HTTP public products and their exact tests, fixtures, tools, documentation, examples and license/NOTICE material:

- `MCPHTTP`
- `MCPHTTPClient`
- `MCPHTTPAuthorization`
- `MCPClientAuthorization`

Remove the mutable Core branch dependency only through an approved, immutable compatible dependency/distribution decision. Preserve host-owned AsyncHTTPClient injection, OAuth identity/resource boundaries, TLS verification, listener lifecycle and HTTP write ownership. No H3/H4/H5 gap may be hidden by copying source into the monorepo.

### 5.3 MCPInProcess — U05

The new production product must have an explicit contract for:

- direct dispatch without TCP, HTTP framing or subprocess;
- explicit host trust/principal and origin/session binding;
- request/response correlation and terminal outcome semantics;
- cancellation, backpressure, bounded queues and joined ownership;
- per-session shutdown that does not stop unrelated origins on a shared Server;
- exact error and raw-value preservation.

It must not alias `MCPServerTesting.LoopbackTransport` or the real TCP HTTP loopback. Use test-first RED/GREEN evidence and an independent public consumer.

## 6. Platform admission — U06

All four profiles remain mandatory:

| Profile | Required evidence |
|---|---|
| A — Dedicated server | macOS/Linux native Debug/Release; STDIO and HTTP server lifecycle; actual supported Linux ARM64/x86_64 runtime |
| B — Remote client | macOS/iOS/iPadOS/Linux where applicable; HTTPS/OAuth; product-specific iOS resolution/build/link and actual minimum-runtime evidence |
| C — Embedded provider | Direct in-process and real HTTP loopback separately, with trust, cancellation, backpressure and recovery |
| D — Foreground mobile server | Real iOS/iPadOS device, explicit session and local-network authorization, foreground/background transition, shutdown and recovery |

Minimum deployment floors must be tested on actual supported runtimes where required; cross-linking with a modern SDK is not runtime proof. iOS simulator builds do not replace device evidence for Profile D. Ubuntu 24.04 LTS is the proposed first Linux lane and 26.04 an additional lane; exact images and toolchain digests must be admitted before use. Intel macOS is not inferred from ARM64.

WASI W0 is a separate selective feasibility gate before API freeze. It is not a fifth mandatory native profile. Browser support is separate and cannot be inferred from WASI success.

## 7. Developer Kit sidecar

The Developer Kit remains a separate, versioned deliverable under ADR-0002:

- nine planned skill topics;
- DK-R01–DK-R16 initial RC1-accompanying recipe scope;
- DK-R17–DK-R20 only after optional adapter admission;
- independent version, source-bound recipes, host-specific acceptance and publication approval.

It is not a runtime dependency of the SDK and must not introduce automatic tool execution, credential access, framework imports or hidden installation behavior. SDK RC1 and Developer Kit publication have separate decisions.

## 8. Evidence and release controls

Every gate must be tied to the exact source commit, tree, dependency graph and execution environment. Preserve failures and RED/HOLD evidence.

A qualification record must include, as applicable:

1. repository, branch, exact commit and tree;
2. exact donor/SDK source and test inventory, including relevant blob hashes;
3. Swift/compiler/Xcode/SDK/OS, architecture, runner identity and device/runtime;
4. root and fixture manifests/locks plus actual resolved checkout identities;
5. exact commands, raw logs, per-test/per-scenario receipts, stage exits and final process exit;
6. before/after source and dependency integrity checks and clean worktree;
7. archive name, byte count and SHA-256, with private raw logs/credentials retained only in approved custody;
8. explicit PASS/HOLD/RED/SKIPPED/WARNING classification and reviewer decision.

Rules:

- A source import does not inherit donor qualification.
- A resolver pass is not a compile, link or runtime pass.
- A local SwiftNIO revert is diagnostic evidence, not official dependency admission.
- A cooperative pre-write checkpoint is not proof of actual NIO write suspension.
- A test count or final build marker cannot override a failing command, missing receipt, warning policy or integrity error.
- Do not widen deadlines, weaken assertions, suppress known issues, use unsafe flags or silently alter the frozen conformance reference to obtain green.
- Do not overlap heavy Core/HTTP native runs on the same physical Studio. Verify actual free space and runner activity; never auto-clean evidence or caches.
- No hosted spending, runner registration, workflow dispatch, credentials, tag, release, visibility change, donor archive/rename, force-push or merge without explicit authorization.

## 9. RC1 definition of done

RC1 is eligible for a maintainer Go/No-Go only when:

- U00 preservation and evidence custody are admitted;
- U01 native scaffold and authorized CI lanes are admitted;
- U02 has an exact version-based combined dependency graph and product/platform isolation proof;
- Core and HTTP donor release blockers are closed on exact identities;
- all 19 existing products and both internal targets are conserved, with the 20th public product implemented and admitted;
- all four deployment profiles pass their applicable Debug/Release, conformance, runtime and lifecycle requirements;
- frozen server/client required scenario sets and approved extensions pass with explicit warning/skip accounting;
- fresh external versioned consumers work against the final package graph;
- public API/symbol graph, DocC, README, SemVer, examples, SECURITY, LICENSE/NOTICE, license inventory and SBOM are reviewed;
- U07 ownership/delta reconciliation is complete;
- independent review has examined the exact final commit/tree and all evidence.

**Until then: RC1 HOLD.** This roadmap itself does not authorize a release or tag.
