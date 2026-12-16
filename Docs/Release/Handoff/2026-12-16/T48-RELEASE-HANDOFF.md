# Swift MCP SDK — T−48 release-control dossier

**Snapshot:** 2026-12-16 · **Disposition: SDK RC1 HOLD / SECURITY HOLD / MCPFS POST-RC1 HOLD.**  
**Mission:** dedicated Codex session owns the final evidence-led release campaign across the repository. This document consolidates the live queue; it neither changes the approved scope nor admits a release. T−48 is relative to an intended cut, not an asserted deadline or fixed release timestamp. A missed gate means postpone or narrow claims only by explicit maintainer decision, never waive silently.

## 1. Start here — authority and division of work

Read root [AGENTS.md](../../../../AGENTS.md), [Agents-App.md](../../../../Agents-App.md), [RC1 Backward Roadmap](../../RC1-BACKWARD-ROADMAP.md), [Sprint Plan](../../RC1-SPRINT-PLAN.md), the ADRs and relevant qualification records before editing. The [standing mandate #12](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12), [release authority #1](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/1), [Wave 1 #23](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23) and [CPW03 #83](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83) govern SDK execution; [MCPFS #86](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/86) and [#97](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/97) govern the **separate post-RC1** consumer workstream. Preserve all governance. The new session is implementation/release coordination lead, not its own independent reviewer or release approver.

- **CODEX_READY:** refresh refs, identify exact gates, author minimal owner-local RED/GREEN corrections and evidence tooling, run available safe local checks, prepare focused branches/draft PRs, maintain ledger, assemble draft release materials.
- **OPERATOR_REQUIRED:** actual Studio/MacBook, Linux ARM64/FUSE, iOS/iPadOS device/minimum runtimes, original host-bound binaries or private raw evidence, authorized native runner windows and credentials.
- **REVIEW_REQUIRED:** independent source, security, license and evidence review, exact-tree gate acceptance.
- **MAINTAINER_DECISION:** scope/public API/dependencies/security decisions, runner approval, protected merges/tag/releases/visibility/settings, or publication. **BLOCKED** if a predecessor or exact evidence is absent.
- Do not silently downgrade any gate, execute unreviewed archive scripts, use a moving dependency or scope, lower thresholds or erase RED. Donor repos remain read-only unless explicitly authorized.

## 2. Source of record and custody (no source admission)

The repository is public; no raw host logs, credentials, private archive contents or private paths have been uploaded. Twelve matching local checkouts in the available workspace were clean, including two CPW03 source worktrees and restored historical/consumer witnesses. Other machines are not visible: the next session must obtain owner attestations/actual status for any additional clone. An ordinary Git remote transport was unavailable here, so GitHub's Git-data API created **new commit headers but the exact original trees**, preserving all eight increments. A separate local restoration path recreates the original commit object identities, not merely equivalent source.

| Lane | Remote head at snapshot | Original execution/candidate identity | Tree |
| --- | --- | --- | --- |
| main (unchanged) | `68803f5db833d50673750aad40c6f91adeaed371` | main, not release candidate | check live |
| SDK canonical draft [#22](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/22), `work/rc1-first-integrated-sdk` | `073af7f74f5876c5704d72ac8e3f044e3ac13258` | same | `a42e95360ff5a25fef86dbe5cd41a76fabc7bfb8` |
| CPW03 D4 source custody, `work/rc1-cpw03-d3-http-owner-r1` | `71c42a63bbe1c302dd6c231bad20eae59fe6bfbe` | `4cff2fd8ee77698cfe849ffea175470498bf59f2` (D4 Release RED) | `3e346aae056d72285397608a084380fdb96f32f6` |
| CPW03 D5 source custody, `work/rc1-cpw03-d5-tls-owner-diag-r0` | `64500fbb5004361f9359463d4d3f3ba708dbfebf` | `5f0d765578cd1ff1887b7701bc24339beceedb3a` (PREPARED_NOT_RUN) | `7a848c9049c59f371f500360ad5964b2101e5036` |
| MCPFS Wave 1, `work/mcpfs-rc-w1-product-closure` | `7e5b3ca9837489e42fd1dbe9c45f3b888e1863d9` | R3 remote successor to R2 handoff | `9e0dd9418e6e215925ebafb80968d2817f1ad990` |
| SEC04 governance [#46](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/46) | `9b543fe878712875b73d4e5ed21921aa13e55279` | historical policy/ledger; re-reconcile only | historical |
| Shared API [#70](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/70) | `0fb31f0b30ca4ed83d7f758b5588fea0374fcaa4` | proposed ResourceReadResult; not admitted | historical |

[Source custody record](source-custody.json) binds all eight original commits, eight exact remote tree/parent readbacks, raw original commit object bytes and 22 distinct uploaded blobs. Complete recursive tree readback: D4 **880/880**, D5 **880/880** entries match path, mode, kind and blob SHA; remote API commits are new identities and must never be cited as native executions. Original branches and #22 remain separate. The MCPFS branch advanced independently to R3; do not reset it.

### Fresh clone and original source restoration

In a fresh full clone (not shallow) obtain all three branches and handoff, then validate without altering a working tree:

```bash
git fetch origin
git branch -a
git status --short --branch
git switch --detach origin/docs/rc1-t48-release-handoff
python3 -B Docs/Release/Handoff/2026-12-16/restore-original-commits.py --repo .
python3 -B Docs/Release/Handoff/2026-12-16/restore-original-commits.py --repo . --restore
git fsck --full --strict
git rev-parse custody/rc1-cpw03-d4-original^{commit} custody/rc1-cpw03-d4-original^{tree}
git rev-parse custody/rc1-cpw03-d5-original^{commit} custody/rc1-cpw03-d5-original^{tree}
```

Expected original IDs and trees above. The script creates only local custody refs, no checkout or push. Use original IDs in source-bound native operator kits. Never force-update the public API-created refs. If a normal Git transport is subsequently available, propose new explicitly named original custody refs (no overwrites) to preserve originals server-side. Develop only on dedicated worktree/branch from the appropriate verified baseline. Compare changed paths before any integration, including shared HTTP owner and consumer. Do not equate public source transfer or restoration with qualification. For MCPFS R2 original ID `5408cb670707e110ccd2618c3cc6622435f9d3c4` / tree `c9f256e72305b01fcdc48268c1860594b8abc274`, follow [#97](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/97) and branch-native restore tool; R3 is not R2.

Restoration utility pre-publication validation: Python parse, fresh isolated synthetic transport using all eight exact trees (original objects absent initially), corrupted raw-commit negative, read-only nonmutation, original eight commit objects and both refs restored exactly, idempotent rerun, strict Git fsck PASS. Remote tree/parent readbacks were verified through GitHub separately; a fresh actual network clone of the SDK branches was unavailable in this environment, so re-run the command above on the first fully connected Codex clone. No native qualification ran in this handoff.

Historical custody: [RCW01](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7701885665) closed 23 ancestral drafts without merges, retained refs; [RCW02](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7757126092) closed #44/#52 without merges, retained exact original bundle and four unique blobs. No wholesale recreation or merge of historical PRs. At this snapshot 86 original remote branches existed, including W1 R3; the source-custody record captures that pre-publication map. Two new source refs and one docs/handoff ref are deliberate; refresh live values and preserve concurrent successor work.

## 3. Critical path — SDK, no release without RED closure

| Task / gate | Current disposition | Next admissible action and evidence |
| --- | --- | --- |
| CPW02, CPW03-A/B | accepted scoped on **073af7f** only | Preserve CPW02 Run005 (54 named/83 minimum, 19 JOINED), [A Debug acceptance](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7653409306) 871/871 functions, [B optimized testable Release acceptance](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7657440370) 866/866 functions, distinct Release fixtures. Not passes for a changed tree. |
| CPW03-C / S04-T03 | physical writer closure HOLD | Reconcile C1-R4 and C2B/C2C/D1/D3 raw receipts on exact identities. Distinct DATA/KEEPALIVE, HEAD/STATIC/FINISH and direct STDIO poll. Require target-specific real suspension, causal deadline/cancel, joined owners, zero pending, no duplicate terminal, recovery; no cooperative pre-write substitute. Review all historical REDs and any missing evidence. |
| CPW03-D4 / D5 | **D4 exact native Release RED confirmed**, D5 diagnostic prepared not run | [Independent RED](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7757275577): 877 discovered, 876 positive, 1125/1126 prospective cases, 20/21 targets; root full exit 1 despite successful root/fixture builds. TLS overlap drainDeadline residual; recover exact D4 Debug return if exists. [D5 handoff](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83#issuecomment-7760501968) diagnostic A/B and independent review, then minimal owner-local RED/GREEN repair, no masked assertion/deadline increase or speculative dependency change. |
| CPW03-D / SEC04 / S09-T04 | SECURITY HOLD | Reconcile #46 policy and ledger with actual canonical 27-pin graph; current official advisory/applicability/reachability, separate Crypto/NIOSSL BoringSSL/X509 assessments, provenance, LICENSE/NOTICE, inventory/SBOM, version constraints and public intake. No outdated policy transplant, automatic version bump or self-waiver. |
| Shared SDK seam / #64–66, #70, #89 | MAINTAINER_DECISION / REVIEW_REQUIRED | Reconcile exact public owner contracts and consumer need; compare overlap with #96 and D5 candidate, do not cherry-pick blindly. #70 not a released API. |
| CPW04 / S08 / U06 | not finally admitted | Final exact-tree Linux x86_64 + ARM64 Debug/Release and runtime; actual macOS 15+ and iOS/iPadOS 18+ minimum-runtime/product isolation, Profile D actual device. Native transport/lifecycle and fixtures per profile; frozen official conformance exact required scenario sets and approved extension scope; retain every warning/skip/optional diagnostic, outer exit. |
| CPW05 / S09–S10 | BLOCKED | Full donor reconciliation and owner cutover; 19 existing public products plus production MCPInProcess (20), two internal targets remain non-public; symbol/API/SemVer/README/DocC/examples, license/NOTICE/SBOM, exact versioned independent consumers. Draft release materials, independent review and written maintainer decision only on final immutable commit/tree/graph. |

**D5 immediately next:** source and tool recovery, actual D4 Debug return if exists, exact old binaries lane A only if original stat/ELF and dependency identities bind; no build. Lane B in a fresh source/scratch/cache with explicit operator authorization. Both use a finite prospective test plan without retry-to-green. Diagnose rather than assume the TLS shutdown cause; compare controlled and natural observations, distinguish hypothesis from causal witness. Preserve D4 RED regardless of later observations. Review kit before executing. For heavy builds require confirmed exclusive host, Swift 6.4.2, actual >=16 GiB entry and >=4 GiB live across applicable filesystems. D4 final free was below entry guard (16,364,507,136 bytes). No cleanup, new host or heavy dispatch without authorization. Actual Studio builds serialized; MacBook services not assumed independent.

Scope: frozen MCP 2026-07-28; OAuth A1–A5 mandatory, A6 deferred; full Tasks extension beyond RC1. Preserve four required deployment profiles: A dedicated server, B remote client, C both direct in-process and real HTTP loopback, D foreground mobile server. WASI selective feasibility, no browser/daemon claim. Distribution official immutable versioned upstreams, no shipping local patch/donor branch/raw revision dependency. Swift tools 6.4 / Swift 6.4.2 qualification; macOS 15, iOS/iPadOS 18, Ubuntu x86_64/ARM64. Reverify actual final manifest/pins, product/platform applicability and all existing release authority. Developer Kit remains independent, no implicit publication.

## 4. MCPFS — separate track; no RC1 release claim

Existing pinned [W1 handoff](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/29d79234775e256efe57b98a5e249d2c534bb058/Experimental/MCPFilesystemRuntime/WAVE1-HANDOFF.md) and latest [R3 readiness](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/7e5b3ca9837489e42fd1dbe9c45f3b888e1863d9/Experimental/MCPFilesystemRuntime/WAVE1-READINESS.md) are authoritative scoped evidence. R3 adds five malformed-wire cases with mutation negative; reported local Swift 6.4.2 x86_64 portable Debug/Release 67 tests, runtime with root-lock seed 20 tests in four suites, 12/12 broker and 4/4 signal checks. This is not ARM64 physical evidence. Standalone resolution drifted 18/27 pins without root seed — maintainer decide lock policy; exact native qualification uses reviewed root-lock seeding and no automatic resolution. Preserve original R2 restoration, all R3 historical drifted runs and cache watch historical 3/4 HOLD.

- W1: review R3 manifest; no silent expansion of R2 launcher. Missing ACK bound, W02 quiet-window, W09 silent-peer policy require maintainer decisions; W08 authorization revocation needs P04 fixture. Native ARM64 Debug/Release 60 planned executions + 23 CLI checks, seven default physical cases, extra W02 cases only after authorization.
- W2 **blocked on accepted SDK successor**, not merely the D5 branch existing. Reconcile all eight SDK seams incl. #70 overlap on one exact graph, requalify root and consumer, prior 15 physical cases and approved watch cases.
- P04/P05/W3: compatibility/reference contract and security negatives, native FUSE ownership/credential isolation, lifecycle, no replay, supply chain, install/upgrade/rollback rehearsal, package boundaries and distribution/signing, independent GO. Preserve default deny, owner-only mount, exact UTF-8/JSON, finite budgets, no hidden credential/log exposure; no privileged fallback.
- #86 is explicitly post-RC1, #97 current consumer session. MCPFS R3 recommends NO-GO for MCPFS release/support claim at next SDK cut. This does **not** make MCPFS a mandatory SDK RC1 gate by itself. Shared defects that contradict SDK mandatory gates still block SDK.

## 5. Private evidence handover

Raw host evidence remains private in operator/project custody. Source-only launchers and review scripts copied under [operator-source](operator-source/README.md) for inspection are **not a runnable substitute** for byte-complete original kits; obtain originals through maintainer-provided private transfer, verify length/digest, review before execution. Never put archives with host context, credentials or raw logs in this public repo.

| Artifact / scope | Size | SHA-256 or reference |
| --- | ---: | --- |
| `CPW03-D5-TLS-OWNER-DIAG-R0.zip` | 2,633,608 | `e75b8e03761d576b2461dd76b3d314806912fe1b09f2a7f25530d78dec4f639e` |
| `rc1-cpw03-d4-r1-release-001-Return.zip` | 681,510 | `42786c6cc8cf060f7302b1b177e91188e140080e88227c0a228ed97ecfad8dd2` |
| D4 original kit | check kit | `72e6c2b048c5ae8020c4b0c64007d64afc1f2f1f1ca46d03cd6ec140819466a0` |
| D4 Debug actual return | NOT LOCATED | request; never substitute accepted predecessor |
| `RCW02-Historical-Qualification-Custody-20261216.zip` | 2,457,718 | `04f93dbd3f62720b1f4c2aba177a6497ccf1467be07ac0ff11f0c898d63a1049` |
| `MCPFS-RC-W1-R2.zip` | 474,289 | `0a3af85c142fff136a06d8976e35ec629453cf4722a47b1575f38f20b244cd4c` |
| MCPFS R3 local x86_64 (unseeded / seeded) | 17,698 / 17,006 | [R3 evidence record](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/7e5b3ca9837489e42fd1dbe9c45f3b888e1863d9/Experimental/MCPFilesystemRuntime/WAVE1-READINESS.md) |

Keep originals, all SHA receipts, before/after graph and exact checkout identity; record actual custody availability on next session. Never infer test success from a ZIP, a source tree or successful restoration.

## 6. T−48 to T0 execution: conditional checkpoints

| Window relative to intended cut | Deliverable / stop rule |
| --- | --- |
| T−48: intake & freeze scope | Full clone, all refs/PRs/issues/workflows/tags/releases/live runner state, exact custody recovery, diff current source against this record. Declare blockers and evidence owner. Prioritize D5, SEC04, existing required platform gates; obtain explicit operator windows and maintainer decisions. No native run without preflight. |
| T−48 → T−36: critical repairs & preparation | D5 actual diagnosis and independent source/trace review; test-first smallest product correction if warranted, keep original RED and exact proof. Prepare SEC04, API/docs/consumer maquettes in independent worktrees, no blind merges. |
| T−36 → T−24: candidate integration & qualification | Only approved scope; prepare focused PR(s), compare exact source, lock and ownership. On actual accepted successor: root native Debug/Release, physical writer, fixture, conformance, platforms, independent consumer, security and graph. Changed tree invalidates affected results; no early tag. |
| T−24 → T−12: independent reconciliation | Freeze candidate commit/tree/graph; reconcile each U00–U08 / S01–S10 on exact identities. Verify raw archives/checksums, actual named test cases, skips/warnings/exits; security/license/SBOM; public API and documentation, donor attribution; distribution/rollback and release notes. If any gate RED/HOLD/NOT_RUN, report NO-GO or HOLD and replan. |
| T−12 → T0: release decision | Present independent Go/No-Go packet, user-approved version/tag and explicit merge/publish authorization. Only after written exact-tree Go and approvals perform normal non-force integration, fresh clean remote checkout/CI checks, official annotated/signed tag per ratified policy, verify tag resolves to accepted SHA/tree, prepare draft release with precise supported scope, validate artifact hashes and versioned fresh consumer, get publication authorization, publish, verify remote release/tag and final consumer. If main changes after qualification, re-evaluate/requalify. |
| T0+ | Verify release is retrievable, immutable identifiers and checksums, published version-based consumers, docs/links, CI/release metadata; notify maintainer. Record residuals without claiming unstated support; preserve rollback plan and evidence; no destructive tag rewrite or branch deletion. If publication fails, stop and report actual state; corrective release requires explicit decision. |

No promised 48-hour completion. If gate evidence cannot realistically be acquired in the window, **NO-GO** is a valid result. No tag version or release date is assumed.

## 7. Definition of handoff completion and release return

Maintain one living queue linked to #83 and the coordinating handoff issue. Each checkpoint: lane/task ID; exact base and proposed candidate/head and tree; path diff and provenance; source/graph/fixtures/toolchain/runtime; command, exit, named cases and warnings/skips, receipt/ZIP SHA-256 and private custody; actual execution versus preparation; reviewer/maintainer decision; unresolved blockers, owner, next admissible action. Record all remote ref changes, verify no accidental drift of unrelated refs and no external side effects claimed. Review all required gates; only independent evidence and explicit maintainer release authority can produce RELEASE_ADMITTED.

First action for Codex: read [CODEX-KICKOFF.md](CODEX-KICKOFF.md), perform read-only intake/restoration and publish a living prioritized blocker table; then execute dependency-ready work under the standing mandate. Continue autonomously where safe, pause at genuine protected decisions. Never treat this dossier or source transfer as release GO.
