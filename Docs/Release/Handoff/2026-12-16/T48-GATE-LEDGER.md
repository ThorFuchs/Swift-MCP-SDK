# T−48 living release gate ledger — Swift MCP SDK RC1

**Coordinating issue:** [#98](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/98) · **Execution issue:** [#83](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/83) · **Mandate:** [#12](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12)
**Disposition:** SDK **RC1 HOLD / SECURITY HOLD** · MCPFS **POST-RC1 HOLD** (separate lane, #86/#97) · default verdict **NO-GO** until every mandatory gate is ACCEPTED.

This ledger is coordination, not admission. It does not grant GO, merge, tag or publication. Every row names the exact identity it applies to; a changed tree invalidates affected rows.

## 1. T−48 intake receipt (2026-12-16, release-lead session)

Fresh clone of `ThorFuchs/Swift-MCP-SDK`, unshallowed full history, all 90 remote branch refs fetched.

| Item | Observed | Matches dossier |
| --- | --- | --- |
| `main` | `68803f5db833d50673750aad40c6f91adeaed371` / tree `4364202b1a83bf4563ca24e61c913cc2c79d7955` | yes, unchanged |
| #22 `work/rc1-first-integrated-sdk` | `073af7f74f5876c5704d72ac8e3f044e3ac13258` / `a42e95360ff5a25fef86dbe5cd41a76fabc7bfb8` | yes, draft |
| D4 custody `work/rc1-cpw03-d3-http-owner-r1` | `71c42a63bbe1c302dd6c231bad20eae59fe6bfbe` / `3e346aae056d72285397608a084380fdb96f32f6` | yes |
| D5 custody `work/rc1-cpw03-d5-tls-owner-diag-r0` | `64500fbb5004361f9359463d4d3f3ba708dbfebf` / `7a848c9049c59f371f500360ad5964b2101e5036` | yes |
| MCPFS `work/mcpfs-rc-w1-product-closure` | `7e5b3ca9837489e42fd1dbe9c45f3b888e1863d9` / `9e0dd9418e6e215925ebafb80968d2817f1ad990` | yes (R3) |
| Handoff `docs/rc1-t48-release-handoff` | `6bcde895be7c6d18a96ef9416cbba381d5254f79` / `0b10a7275cd686cf7f4a9db16413334f2c5e93bc` | yes |
| Remote branch count | 90 | **no — 89 expected; see finding F1** |
| Tags / GitHub Releases | 0 / 0 | yes |
| Workflows | only `pages-build-deployment` (no CI) | yes |
| `main` branch protection | none configured | new observation (F3) |

**Original object restoration.** `restore-original-commits.py` (inspected first: writes only local objects and two local refs) — read-only verify `CUSTODY_RECORD_VERIFIED_READ_ONLY` (8 commits), `--restore` → `ORIGINAL_COMMITS_RESTORED`, idempotent rerun identical, `git fsck --full --strict` exit 0.

- `custody/rc1-cpw03-d4-original` → `4cff2fd8ee77698cfe849ffea175470498bf59f2`, tree `3e346aae056d72285397608a084380fdb96f32f6` ✔
- `custody/rc1-cpw03-d5-original` → `5f0d765578cd1ff1887b7701bc24339beceedb3a`, tree `7a848c9049c59f371f500360ad5964b2101e5036` ✔
- Local refs only, not pushed. Restoration is custody, not qualification.

Operator source mirror `operator-source/SHA256SUMS`: 5/5 OK.

**New findings versus dossier**

- **F1** New remote branch `work/rc1-cpw03-c2c-r2-pilot001-custody` @ `f257665abc1a889874af7e54f698544aafe662d1` (pushed 2026-12-16 18:48 +01:00, after the handoff). Parent chain `073af7f → e861396 (C2B-R0) → d2b2e79 (C2C-R1) → f257665`; commit message "preserve R2 Pilot001 compiler RED exact source tree (not admitted)". Test-only paths. Owner/session unknown → owner attestation requested; treated as preserved RED custody, not a candidate.
- **F2** The D4 operator host paths (`/workspaces/...`) show D4 ran on a Linux x86_64 Codespace-class host. The project cloud container is the same OS/arch class (Ubuntu 24.04 x86_64, 4 CPU, 15 GiB RAM, ~60 GB free) and can install the exact Swift 6.4.2 toolchain. Earlier project work on 073af7f observed `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` flaky 1/95 isolated Release runs here. A cloud-scoped D5 diagnostic is therefore feasible without any operator runner — evidence class **CLOUD_SCOPED**, never a substitute for the operator Lane A/B return.
- **F3** `main` has no branch protection; protected-action discipline is procedural only.
- **F4** D4 Debug actual return still **NOT LOCATED**.

## 2. Gate ledger (mandatory SDK gates)

| ID | Gate | Identity | State | Owner | Next admissible action |
| --- | --- | --- | --- | --- | --- |
| G01 | Source custody D4/D5 originals | 4cff2fd8 / 5f0d7655 | **PASS_SCOPED** (restored, fsck) | release lead | none; preserve |
| G02 | CPW02 + CPW03-A/B | 073af7f only | ACCEPTED (scoped to 073af7f) | Control Tower | re-qualify on successor |
| G03 | CPW03-C physical writer closure (S04-T03) | C1-R4, C2B/C2C/D1/D3 | **HOLD** | operator + reviewer | reconcile raw receipts; F1 owner attestation |
| G04 | CPW03-D4 native Release | 4cff2fd8 | **RED_CONFIRMED** (876/877; `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` .drainDeadline) | — | preserve; never overwrite |
| G05 | CPW03-D4 native Debug | 4cff2fd8 | **NOT_RUN / NOT LOCATED** | operator | request actual return |
| G06 | CPW03-D5 TLS owner diagnosis | 5f0d7655 | PREPARED_NOT_RUN (operator); **cloud-scoped run in progress** | release lead / operator | T1 below; operator Lane A still needs original binaries |
| G07 | D5 repair (owner-local RED/GREEN) | successor of 4cff2fd8 | PLANNED | release lead → reviewer | only after diagnosis distinguishes cause |
| G08 | SEC04 security policy/ledger vs 27-pin graph (#46) | 073af7f graph | **SECURITY HOLD** | release lead → security reviewer → maintainer | refresh advisories, reconcile #46 |
| G09 | Shared SDK seams #64–66/#70/#89 | — | MAINTAINER_DECISION | maintainer | decision packet; not RC1-required unless admitted |
| G10 | CPW04 Linux x86_64 Debug/Release on final candidate | successor | NOT_RUN | release lead (cloud) + operator | after G07 |
| G11 | CPW04 Linux ARM64 Debug/Release | successor | NOT_RUN | operator | operator window |
| G12 | macOS 15 / iOS-iPadOS 18 runtime, Profile D device | successor | NOT_RUN | operator | operator window |
| G13 | Frozen conformance (server/client required sets) | successor | NOT_RUN on successor (073af7f: 37/37, 32/32 required; HOLD reasons retained) | release lead | rerun on successor |
| G14 | Profiles A/B/C/D runtime matrix | successor | NOT_RUN | release lead + operator | after G10–G12 |
| G15 | API freeze / SemVer / symbol diff | successor | NOT_RUN | release lead → maintainer | prepare symbol inventory |
| G16 | DocC, README (#26/#27), examples | successor | NOT_RUN | release lead | draft in parallel |
| G17 | LICENSE / NOTICE / provenance / SBOM | successor graph | NOT_RUN (proposed NOTICE exists) | release lead → license review | draft SBOM from Package.resolved |
| G18 | Versioned external consumers | release tag | NOT_RUN | release lead | after tag approval only |
| G19 | Independent exact-tree review + Go/No-Go | final candidate | NOT_RUN | independent reviewer + maintainer | T−12 |
| — | MCPFS (#86/#97) | 7e5b3ca | POST-RC1 HOLD, recommendation NO-GO | MCPFS thread | coordinate only; **not an RC1 gate** |

## 3. Prioritized execution queue

1. **T1 (CODEX_READY, running)** D5 cloud-scoped diagnostic on restored original `5f0d7655`: Swift 6.4.2, Release + `-enable-testing` + `-DCPW03_D5_TLS_DIAGNOSTIC`, `--disable-automatic-resolution` on the committed lock, fixed finite schedule (`NAMES + CONTROLS + NAMES`, as the D5 kit), no retry-to-green; plus a matching baseline schedule on `4cff2fd8`. All exits/streams retained, archive SHA-256 recorded. Labelled CLOUD_SCOPED.
2. **T2 (CODEX_READY)** Raw trace review: correlate `requests.drain.*`, channel close/inactive, CloseNotify and peer timestamps; distinguish hypothesis (NIOSSL 5 s orderly shutdown vs SDK 2 s drain) from causal witness.
3. **T3 (CODEX_READY → REVIEW_REQUIRED)** If causally shown: failing regression first, smallest owner-local fix in `MCPHTTP`, no deadline increase/assertion weakening/dependency change; focused draft PR on a new branch off 4cff2fd8 lineage.
4. **T4 (CODEX_READY)** SEC04 refresh: current advisories for the 27 pins, reconcile with #46 ledger; decision packet.
5. **T5 (CODEX_READY)** API inventory/SemVer baseline, SBOM/NOTICE draft, release-notes skeleton, docs gaps — in parallel, docs-only.
6. **T6 (OPERATOR_REQUIRED)** D4 Debug return; D5 Lane A on original binaries; ARM64, macOS/iOS/device windows.
7. **T7 (MAINTAINER_DECISION)** F1 owner, #70/#64–66 scope, MCPFS lock policy (via #97 thread), version/tag scheme.

## 4. Change log

- 2026-12-16 — Intake receipt, restoration, initial ledger (this commit). No remote ref modified other than this session's own branch.
