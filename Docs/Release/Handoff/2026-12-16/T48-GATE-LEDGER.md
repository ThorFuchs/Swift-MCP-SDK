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

- **F1** New remote branch `work/rc1-cpw03-c2c-r2-pilot001-custody` @ `f257665abc1a889874af7e54f698544aafe662d1` (pushed 2026-12-16 18:48 +01:00, after the handoff). Parent chain `073af7f → e861396 (C2B-R0) → d2b2e79 (C2C-R1) → f257665`; commit message "preserve R2 Pilot001 compiler RED exact source tree (not admitted)". Test-only paths. **Resolved (maintainer-relayed handover, 2026-12-16 23:02 UTC):** from the parallel SDK Control Tower session; tree `73b264e46bb968601c926d97f076df9ae44c6916`; sole purpose preserving the Pilot001 compiler RED (return `rc1-cpw03-c2c-r2-cb7f5ece-pilot001-Return.zip`). **RED-CUSTODY — NOT ADMITTED**; no integration or cherry-pick.
- **F2** The D4 operator host paths (`/workspaces/...`) show D4 ran on a Linux x86_64 Codespace-class host. The project cloud container is the same OS/arch class (Ubuntu 24.04 x86_64, 4 CPU, 15 GiB RAM, ~60 GB free) and can install the exact Swift 6.4.2 toolchain. Earlier project work on 073af7f observed `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` flaky 1/95 isolated Release runs here. A cloud-scoped D5 diagnostic is therefore feasible without any operator runner — evidence class **CLOUD_SCOPED**, never a substitute for the operator Lane A/B return.
- **F3** `main` has no branch protection; protected-action discipline is procedural only.
- **F4** D4 Debug actual return still **NOT LOCATED** (confirmed by handover: `CPW03-D4-R1-Return(1).zip` is the operator preparation kit despite its name; `rc1-cpw03-d2-debug-001-Interrupted-Evidence-Return.zip` is an older interrupted run, not D4).
- **F5** Handover reports an executed **D5 Lane A** operator return `rc1-cpw03-d5-baseline-001-Return.zip` SHA-256 `68360965ff8ac0384f8b6c2c69f0a7720306a309dd67d091c81c92c16a81e80a`: manifest 35/35, original D4 commit, 42/42 ELF identities, source/checkouts unchanged; isolated lifecycle 3/3 PASS and HTTPS overlap 3/3 PASS (child close ≈30 ms). D4 full-run RED is not reproduced in isolated replay — consistent with the cloud-scoped R0 (§5). Not yet independently reviewed by this session (private custody).
- **F6** Original bundles re-verified by handover: D4 `CPW03-D4-R1/owner-source.bundle` SHA-256 `26bd77732ded1d906b2500178c39e812515901ed200a53ce3882e96f065ed05d`; D5 `D5-TLS-OWNER-DIAG-R0/diagnostic.bundle` SHA-256 `1e38bbdfa42c29ce29da22ab76df8ce888f3d0f136436ad16bba215d3e303e1f`.
- **F7** Draft PR #99 was opened against `main` and therefore displayed the whole RC1 lineage (199 commits / 269 files). Base retargeted to `docs/rc1-t48-release-handoff` (now 3 commits / 1 file). Never merge it as-is to main.
- **F8** Evidence inventory additions (private custody, to be ingested and reviewed): `rc1-cpw03-c2c-r2-cb7f5ece-pilot001-Return.zip` (compiler RED), `…-pilot002-Return.zip` (characterisation, 4 REDs retained), `…-pilot002-qualification001-Return.zip` (9 scoped physical witnesses PASS on `b7fccc960c889e60b1111a968ff19dcfc1325f0e`, SHA-256 `33a371de6c78e925f772074aa0fc84659c9fd754a9388ca34a1eed4e309cef9e`), `rc1-cpw03-d2-debug-001-Interrupted-Evidence-Return.zip`, `rc1-cpw03-d5-baseline-001-Return.zip`, plus reviews `cpw03-c2c-r2-pilot002-independent-review.json`, `cpw03-c2c-r2-q01-independent-review.json`, `cpw03-d2-interrupted-independent-review.json`. Owner attestations for external MacBooks/Mac Studio/Codespaces remain outstanding.
- **F9** `nativeHTTPH4KeepaliveWritePressureWitness` Debug RED observed earlier in this project's cloud container on 073af7f is **not** in independent evidence; it maps to G03 (S04-T03, contract `Docs/Release/Proposals/CPW02-R4-H4-KIND-CONTRACT.md`) and G05/G10. Historical scoped Q01 PASS must not mask it; DATA and KEEPALIVE remain separate physical witness obligations. Needs a recorded cloud-scoped reproduction.

## 2. Gate ledger (mandatory SDK gates)

| ID | Gate | Identity | State | Owner | Next admissible action |
| --- | --- | --- | --- | --- | --- |
| G01 | Source custody D4/D5 originals | 4cff2fd8 / 5f0d7655 | **PASS_SCOPED** (restored, fsck) | release lead | none; preserve |
| G02 | CPW02 + CPW03-A/B | 073af7f only | ACCEPTED (scoped to 073af7f) | Control Tower | re-qualify on successor |
| G03 | CPW03-C physical writer closure (S04-T03) | C1-R4, C2B/C2C/D1/D3; D5/D6 Debug (§7) | **HOLD** — cloud-scoped Debug RED H4 keepalive 3/3, FinishDrain 2/3 on D5 and D6 alike | operator + reviewer | reconcile raw receipts; F1 owner attestation |
| G04 | CPW03-D4 native Release | 4cff2fd8 | **RED_CONFIRMED** (876/877; `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` .drainDeadline) | — | preserve; never overwrite |
| G05 | CPW03-D4 native Debug | 4cff2fd8 | **NOT_RUN / NOT LOCATED** (handover confirmed) | operator | only an actual complete operator return changes this |
| G06 | CPW03-D5 TLS owner diagnosis | 5f0d7655 | **CLOUD_SCOPED diagnostic executed, REVIEW_REQUIRED** (§5); operator Lane A NOT_RUN | independent reviewer / operator | review §5; Lane A only with original D4 binaries |
| G07 | D5 repair (owner-local RED/GREEN) | D6-R0 `66ca8fe9` / tree `e0d9436c` (draft PR #100) | **CANDIDATE** — direction chosen by maintainer (complete close after peer input ends; no TLS timeout change). R1 `8bca284d` regular-suite regression CLOUD_SCOPED: RED 2/2 without fix, GREEN 3/3 with fix, MCPHTTPTests 89/89. Withholding peer remains RED by design (falls back to NIOSSL timeout) | independent reviewer → maintainer | independent review; full root Debug/Release suites + fixtures + conformance on the candidate |
| G08 | SEC04 security policy/ledger vs 27-pin graph (#46: `SECURITY-POLICY.md`, `SEC04-VULNERABILITY-LEDGER.json`, `SEC04-A1-LOCAL-GRAPH-RECOVERY.md` @ 9b543fe8) — **RC1 mandatory** | 073af7f graph | **SECURITY HOLD** | release lead → security reviewer → maintainer | §6 draft R0: B-01/02 fixed by 2.38.1; B-03 → upgrade decided, candidate PR #101 qualified cloud-scoped (§8); A-01/02 fixed; A-03/A-04/B-04 provenance open |
| G09 | Shared SDK seams #64–66/#70/#89 | — | **OUT OF RC1 SCOPE** (handover recommendation: no additional API scope in T−48) | maintainer | separate post-RC1 decision |
| G10 | CPW04 Linux x86_64 Debug/Release on final candidate | D6-R1 (§7) | **CLOUD_SCOPED**: Release 877/878 (IPv6 env), Debug 884/887; not final candidate, not operator | release lead (cloud) + operator | after G07 |
| G11 | CPW04 Linux ARM64 Debug/Release | successor | NOT_RUN (historical: 9 focused SQLite tests Debug+Release on f8f09b4f, Studio AArch64 guest — not admission) | operator | operator window |
| G12 | macOS 15 / iOS-iPadOS 18 runtime, Profile D device | successor | NOT_RUN (macOS 27.3 ARM64 scoped history on 07317eec → REQUALIFY; macOS 15 minimum never qualified; iOS 18 simulator compile/link history → REQUALIFY; no device return) | operator | operator window; plan in `Docs/Release/PRODUCT-READINESS.md` |
| G13 | Frozen conformance (server/client required sets) | D6-R1 (§7) | **HOLD** — required all pass (with warnings `server-stateless` debug, `http-standard-headers`); optional HOLD reasons unchanged | release lead | rerun on successor |
| G14 | Profiles A/B/C/D runtime matrix | successor | NOT_RUN | release lead + operator | after G10–G12 |
| G15 | API freeze / SemVer / symbol diff | successor | NOT_RUN | release lead → maintainer | prepare symbol inventory |
| G16 | Release documentation (correct README/release docs required; #26 full DocC portal not an RC1 gate; #27 partially — content, not that PR) | successor | NOT_RUN | release lead | draft in parallel |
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

## 5. CPW03-D5 cloud-scoped diagnostic R0 (2026-12-16) — REVIEW_REQUIRED

Evidence class **CLOUD_SCOPED**: project cloud container, Ubuntu 24.04 x86_64, 4 CPU, 15 GiB, Swift 6.4.2 (signature-verified official tarball). Not the operator kit, not Lane A/B, no D4 binary reuse. Fresh scratch per lane, shared fresh cache, `--force-resolved-versions resolve` then `--disable-automatic-resolution`, `-c release -Xswiftc -enable-testing` (+ `-DCPW03_D5_TLS_DIAGNOSTIC` for D5). Peer: `operator-source/controlled_peer.py` (SHA256SUMS OK, inspected: loopback only). Fixed schedule, `--no-parallel`, no retry. Archive `CPW03-D5-CLOUD-SCOPED-R0-20261216.zip` 90565 bytes, SHA-256 `bc58e5ae877c1c7a7d41d8d77ac8790f7802387ba2f19caa5d6d584bb19a8b57` (project custody, not in repo). Source before/after unchanged, worktrees clean.

| Lane | Step | Exit |
| --- | --- | --- |
| D4 `4cff2fd8` | resolve / graph / build-tests / list | 0 / 0 / 0 / 0 |
| D4 | `boundReadiness…` ×3, `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` ×3 | all 0 (TLS overlap 8.713 s, 3.434 s, 8.832 s — bimodal) |
| D5 `5f0d7655` | resolve / graph / build-tests / list | 0 / 0 / 0 / 0 |
| D5 | `boundReadiness…` ×2, `tlsLifecycle…` ×2 | all 0 |
| D5 | `d5ControlledTLSCooperativePeer` | **1 — `.drainDeadline`, elapsed 5.022 s** |
| D5 | `d5ControlledTLSWithholdingPeer` | **1 — `.drainDeadline`, elapsed 5.022 s** |

D4 Release RED is **not reproduced** here in 3 curl-peer overlap runs; this does not weaken G04 (preserved RED_CONFIRMED).

**Witnesses (cooperative peer, server/peer on one CLOCK_MONOTONIC):** drain completed (active 0) → `closeAll` → application `close.all` at t₀ → peer receives server close_notify +0.007 ms… and flushes its own close_notify +0.09 ms after t₀ → server `channel.application.inputClosed` +0.5 ms → `component.forceClose` and `transport.owner.cancelled` at **t₀+1.99 s with no channel effect** → `channel.socket.close.all` at **t₀+5.000 s** → child inactive, join, service error `.drainDeadline`. Withholding peer: identical 5.000 s socket close.

**Assessment.** (1) The 5 s socket close is independent of peer CloseNotify behaviour, so peer withholding is *not* the cause. (2) The delta equals the pinned NIOSSL 2.38.1 default `shutdownTimeout` (5 s) whose `scheduleTimedOutShutdown` is the only path that closes a `.closing` handler without completion; the timer callback itself was still not directly traced → *strong witness, not yet a direct observation*. (3) SDK owner gap demonstrated: the lifecycle escalation (`forceClose` at the 2 s drain deadline) does not close accepted TLS child channels, so the service deadline cannot bound TLS close. (4) Open: why the received peer close_notify (inputClosed observed) does not complete the server SSL shutdown — candidate NIOSSL half-closure/state interaction; needs NIOSSL-level trace.

**Causal follow-up (source reading, 2026-12-16).** Hummingbird (`HummingbirdCore/Server/Server.swift:296/308`) sets `allowRemoteHalfClosure = true` on child channels. In pinned NIOSSL 2.38.1 `NIOSSLHandler.doDecodeData`, a received CloseNotify (`zeroReturn`) while the handler is already `.closing` and half-closure is allowed only fires `ChannelEvent.inputClosed` and does **not** call `doShutdownStep`; the shutdown therefore completes only via `scheduleTimedOutShutdown` (5 s). This matches the observed `channel.application.inputClosed` at +0.5 ms with no `tls.shutdownCompleted` and socket close at +5.000 s for the cooperative peer. Identical code in upstream `main`/2.39.1 → a dependency bump would not fix it. Additionally, `ServerService.force` always records `.drainDeadline`, so an escalation-time hard close (R-A) bounds the join but cannot make the controls GREEN.

Repair candidates (none applied; MAINTAINER_DECISION/REVIEW_REQUIRED): **R-A** escalation hard-closes tracked accepted channels below the TLS handler (bounds join, still `.drainDeadline`); **R-D** SDK-owned handler completes the close at socket level once the peer CloseNotify arrives after an SDK-initiated close (makes the cooperative case GREEN); **R-B** server TLS `shutdownTimeout` bound to the service drain budget; R-C both. No dependency change, no deadline increase. The cooperative/withholding controls are deterministic REDs usable as the regression first.

## 6. SEC04 reconciliation draft R0 (2026-12-16) — REVIEW_REQUIRED, SECURITY HOLD retained

Scope: #46 working ledger (`Docs/Release/Proposals/SEC04-VULNERABILITY-LEDGER.json` @ `9b543fe8`, dated 2026-12-08, written against swift-nio-ssl 2.37.6 / swift-crypto 4.5.2 / swift-nio-extras 1.35.2) versus the **current 27-pin graph** of #22 `073af7f` (= D6 `8bca284d`, `Package.resolved` unchanged). Evidence class: source/metadata review, no runtime reproduction, no self-waiver.

| Ledger ID | Advisory | Ledger component | Current pin | Finding now | Proposed disposition (needs security review + maintainer) |
| --- | --- | --- | --- | --- | --- |
| SEC04-B-01/02 | CVE-2026-35189 (BoringSSL `nameRelativeToCRLIssuer`, advisory 2026-09-29, fix `9b639f5b3b086508c03f6a4a1792e4a6043777ac`) | swift-nio-ssl 2.37.6 (BoringSSL `8eb25be6`, lacks fix) | swift-nio-ssl **2.38.1**, vendored BoringSSL `f4fa657fc07c4a3741fc0bfd03905d7c84d147af` | **fix is an ancestor of f4fa657** (verified with `git merge-base --is-ancestor` on a fresh BoringSSL clone) | fixed in shipped graph → propose `fixed`, record evidence |
| SEC04-B-03 | CVE-2026-35189 | swift-crypto 4.5.2 | swift-crypto **5.2.0**, vendored BoringSSL `0226f30467f540a3f62ef48d453f93927da199b6` (2025-09-07) | **fix NOT contained**; `v3_crld.cc`/`x_crl.cc` compiled in `CCryptoBoringSSL`; no Swift `Crypto`/`_CryptoExtras` source references X509 — reachability via SDK API not shown | swift-crypto **5.3.0** (2026-12-16) vendors BoringSSL `d6467d08…`, which **contains** the fix → MAINTAINER_DECISION: dependency bump (requalification) vs. documented `not_affected (vulnerable_code_not_in_execute_path)` after reviewed reachability |
| SEC04-B-04 | CVE-2026-121482 | separate NIOSSL/Crypto snapshots | — | identifier not resolvable in public sources consulted (BoringSSL 2026-09-29 advisory lists only CVE-2026-35189 as affecting BoringSSL) | INTEGRITY question: obtain source of this ID; keep `under_investigation` |
| SEC04-A-01 | GHSA-rch3-xxjq-365j (X25519 low-order keys) | swift-crypto 4.5.2 | 5.2.0 | swift-crypto 5.1.2 release notes name this GHSA as fixed | propose `fixed` (5.2.0 ≥ 5.1.2) |
| SEC04-A-02 | GHSA-c24m-vphm-p22w (Scrypt maxMemory) | swift-crypto 4.5.2 | 5.2.0 | fixed in 5.1.2 per release notes | propose `fixed` |
| SEC04-A-03 | GHSA-jwv7-rv4f-rff2 | swift-crypto 4.5.2 | 5.2.0 | not public on github.com/advisories (404) nor in OSV; 5.0.2 notes "bound RSA prime factor recovery" without GHSA | keep `under_investigation`; ask maintainer for source (may be private/unpublished) |
| SEC04-A-04 | GHSA-mq2p-gh4h-r8p6 | swift-nio-extras 1.35.2 | 1.35.4 | not public (404) nor in OSV; 1.35.4 fixes an HTTPResumableUpload overflow crash, 1.35.5 (2026-12-14) an HTTP/2 empty `:status` crash — neither labelled security | keep `under_investigation`; reachability of NIOExtras HTTP/2/ResumableUpload in SDK products to be mapped |

OSV batch query (2026-12-16, purl `pkg:swift/<repo>@<version>` for all 27 pins): **0 known vulnerabilities** reported for every current pin. Control query shows OSV coverage works (swift-nio 2.60.0 returns 3 advisories) but also that OSV does not know the ledger's GHSA IDs → OSV negative is supporting, not conclusive.

**Open for G08:** (1) maintainer decision on swift-crypto 5.3.0 vs. reachability-based VEX for SEC04-B-03; (2) provenance of CVE-2026-121482, GHSA-jwv7-rv4f-rff2, GHSA-mq2p-gh4h-r8p6; (3) independent security review of this table; (4) SBOM/NOTICE from the final graph (G17). Upstream private-report status (nio-ssl submitted, crypto prepared) unchanged.

## 7. D6-R1 candidate qualification, CLOUD_SCOPED Linux x86_64 (2026-12-17) — REVIEW_REQUIRED

Candidate `8bca284d80600d9629a9310a451e84d10533d2c3` / tree `1fa81130dea26ef5976d757d10bb402ac2aa7291` (PR #100), Swift 6.4.2, locked 27-pin graph (`--force-resolved-versions` then `--disable-automatic-resolution`), fixtures `Tools/StdioFixture` + `Examples/StdioServer` built per configuration and exported. Worktree clean before/after; conformance supervisor: `source_and_locks_unchanged: true`.

| Step | Result |
| --- | --- |
| First full attempt | **INTERRUPTED** by cloud container restart during Debug root suite; retained `CPW03-D6-R1-FULL-SUITES-INTERRUPTED-20261216.zip` 28936 B, SHA-256 `177bdd3d9d2161ea99d078a268ae00adf7c5920dc6aad79bf47a390dc6267b98` |
| Debug root `swift test` (21 target runs, 887 functions) | exit 1 — 884 PASS; RED `nativeHTTPH4KeepaliveWritePressureWitness` (no joined throwing `.keepalive` witness), `nativeCPW03C2R2FinishDrain` (`CPW03_C2_WITNESS_NOT_REPRODUCED kind=finish`), `dualLoopbackListenersSharePortAndJoinIndependently` (env: no IPv6 `::1`) |
| Release root `swift test -c release` (21 runs, 878 functions) | exit 1 — **877 PASS**, only RED the IPv6 environment test. `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen` and the new D6 regression PASS inside the full run |
| Conformance `all debug` | HOLD (unchanged reasons): server required 36 SUCCESS + 1 WARNING (`server-stateless`), client required 31 SUCCESS + 1 WARNING (`http-standard-headers`); not scored: `tasks-status-notifications` SKIPPED, 6 deferred auth extensions FAILURE |
| Conformance `all release` | HOLD: server required **37/37 SUCCESS**, client 31 SUCCESS + 1 WARNING (`http-standard-headers`); same not-scored set |
| Debug A/B on D5 original `5f0d7655` vs D6, 2 runs each | H4 keepalive: D5 RED 2/2, D6 RED 2/2; C2R2 FinishDrain: D5 1/2 RED, D6 1/2 RED → **pre-existing, not introduced by D6** (both are G03 physical-witness tests; plain HTTP path, not TLS) |

Archives (project custody): full suites `CPW03-D6-R1-FULL-SUITES-CLOUD-SCOPED-20261217.zip` 302405 B SHA-256 `edb910b8a87221a2948074fafe71f974067b9eda1a8f0ddb813cc1af64e98440`; conformance `CPW03-D6-R1-CONFORMANCE-CLOUD-SCOPED-20261217.zip` 590350 B SHA-256 `8d39ba771724fec9a8e8a4020b09f3eb391fc69512e4ebc7f1389aa419b466f7` (build products excluded); A/B `CPW03-D6-R1-DEBUG-AB-CLOUD-SCOPED-20261217.zip` 196787 B SHA-256 `2fb28af8e578af35e0cd8638542eb8c1fe47c4066f880d8aaa6b78ff83151486`.

Consequences: G07 candidate has no Release regression in this environment; **G03 stays HOLD and now has a recorded cloud-scoped Debug RED** for H4 keepalive (deterministic 3/3 here incl. full run) and an intermittent FinishDrain witness non-reproduction (2/3) — whether these are environment-limited physical stimuli or SDK defects is open and needs the operator physical writer return. Not run: macOS, ARM64, iOS, operator hosts, independent review.

## 8. SEC04-B-03 swift-crypto 5.3.0 candidate (2026-12-17) — REVIEW_REQUIRED

Maintainer decision 2026-12-17: close SEC04-B-03 by upgrade, not VEX. Candidate `d3d3dfd1934b476767980dd307e82dff45dafed3` / tree `534803d206e7769d01d32f211a3e83e20188a9d4` on `claude/rc1-sec04-crypto-530`, draft PR #101 stacked on #100. Floors `from: "5.3.0"` in three manifests; six canonical lockfiles change only the swift-crypto pin (→ 5.3.0 `c6588776c40292b7f35e58d98dd38366e5585a04`, vendored BoringSSL `d6467d0883ec51ec0a1f91736b0fb45c7ae7268f`, verified in the actual checkout). New root lock SHA-256 `3142bf4a0c47123a744606e6b9780200b6d94305706b9098274e01ca56cf45a8`.

CLOUD_SCOPED Linux x86_64 requalification (same method as §7; lock unchanged by the run, worktree clean, conformance `source_and_locks_unchanged: true`): Release root **877/878** (only IPv6 env), Debug root 884/887 (same three as D6: H4 keepalive, C2R2 FinishDrain, IPv6), conformance debug/release required server 37/37 and client 32/32 with the same warnings and optional HOLD reasons as D6. No regression attributable to the bump. Archive `SEC04-B03-CRYPTO530-FULL-CLOUD-SCOPED-20261217.zip` 903055 B, SHA-256 `e33323b68f07d488a0a313ac5a4279abaf3b99fe27c1cabf245b44e7395d4c48`.

SEC04-B-03 proposed disposition: `fixed` in candidate graph, pending independent security review and macOS/ARM64 requalification. G08 remains SECURITY HOLD for B-04, A-03, A-04 provenance and review.

## 4. Change log

- 2026-12-18 00:36Z — Maintainer merged #101 into the D6 branch (not main): `claude/rc1-cpw03-d6-tls-close-completion` → merge commit `e34d3f14aafad114b09c625c3a0c6cecd4d79a26`, tree `534803d206e7769d01d32f211a3e83e20188a9d4` = qualified §8 tree. PR #100 is now the combined D6 + SEC04-B-03 candidate (still draft, not admitted). main `68803f5` and #22 `073af7f` unchanged.
- 2026-12-17 — SEC04-B-03 swift-crypto 5.3.0 candidate (PR #101) requalified Linux x86_64 cloud-scoped (§8).
- 2026-12-17 — D6-R1 full Linux x86_64 qualification + conformance + Debug A/B recorded (§7); G03/G10/G13 updated.
- 2026-12-16 — SEC04 reconciliation draft R0 (§6).
- 2026-12-16 — D6-R1 regression pushed (PR #100 head `8bca284d`); evidence `CPW03-D6-R1-REGRESSION-CLOUD-SCOPED-20261216.zip` SHA-256 `04125d1f1847da0dd7165b8bfef0bf72d39af34d25856d749d6e5582038a7dd7`.
- 2026-12-16 — MCPFS handover (#97) ingested for SDK relevance: its cited repair `f299add6` is the API-created copy of original CPW03-D3 `e2f3601` (identical tree `824ca557049aba511a38a4124a1f087990a2d5db`), already an ancestor of D4/D5/D6 — not an alternative D5 fix. MCPFS confirms EXPERIMENTAL / RELEASE_NOT_ADMITTED / not an RC1 prerequisite. Its SDK asks (missing-ACK establishment deadline, W09 heartbeat/lease, shared lock-seeding script) are post-RC1 SDK-owner items, not RC1 gates; MCPFS needs revocation/H4/TLS/terminal semantics from the accepted successor.
- 2026-12-16 — D6-R0 candidate pushed (`claude/rc1-cpw03-d6-tls-close-completion`, PR #100; parent = original 5f0d7655, so original D4/D5 objects are now server-side under that ref). Evidence `CPW03-D6-CLOUD-SCOPED-R0-20261216.zip` SHA-256 `b723fe92c289c7d79658d3f8ffed579c9efd05fe07141baaa94c1f2beb7d8def`.
- 2026-12-16 23:0x — Ingested maintainer-relayed handover of the previous SDK session (F1 resolved, F4–F9, G05/G08/G09/G11/G12/G16 refined); PR #99 base retargeted.
- 2026-12-16 — D5 cloud-scoped diagnostic R0 executed and recorded (§5); G06 → REVIEW_REQUIRED.
- 2026-12-16 — Intake receipt, restoration, initial ledger (this commit). No remote ref modified other than this session's own branch.
