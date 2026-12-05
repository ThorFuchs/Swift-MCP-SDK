# S01-T01 evidence custody inventory

**Disposition** Prepared for independent review. S01 is active and overall U00-B remains HOLD.
**Authority** S00 ratified at `2664f20afa89a0623ff6e7f8166821321d8b0471`, tree `fcf1722395e1ef3b7edec5a890b351cdc48204e6`. S01-T01 began from `b50d4569218119257b23603d084eed34b0c6e760`, tree `60d5b224344c43d839b157b0938bcffc54380bc5`. [PR #9](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/9) · [Issue #10](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/10)

The [machine-readable register](evidence-custody-inventory.json) is the source of exact per-record values. Qualification reflects the historical review of the named attempt. Local byte custody remains `NOT_VERIFIED` wherever private artifacts must be located or rehashed. The [T02 handoff](S01-T02-OPERATOR-HANDOFF.md) defines the lookup input, approved-root selection and reviewer return.

## Source discovery

| Repository | Exact main commit | Exact main tree | Advertised branches | Open PRs |
|---|---|---|---:|---|
| SDK | `2664f20afa89a0623ff6e7f8166821321d8b0471` | `fcf1722395e1ef3b7edec5a890b351cdc48204e6` | 10 | #2–#8 |
| Core | `1b44c3c91d9f1ce128401e3ba2679555c11ab700` | `0e48f0d522a45115f7acfa6b38c45d0742ffa082` | 18 | #65 |
| HTTP | `2cbedd510b15f510c24373ea45ca4fc9cf754cbe` | `fabf6c96283058dad4fc9cae4667d0b73966dba1` | 24 | #21, #29 |

The register records all advertised heads, commit/tree pairs and path counts from each merge base. GitHub lists 8 SDK, 49 Core and 22 HTTP PR search results in this snapshot. Dedicated review covered SDK #1, #10 and PRs #2–#9, Core #29–#31 and PRs #64–#65, HTTP #12–#14, #22 and #25, PRs #21 and #29, and their linked predecessor receipts, including Core #53 and PRs #57, #60, #61, #62 and #63 and HTTP PR #28. The pinned SDK preservation and audit branches supply the historical overlay and licensing inventories. Read-only Git inspection covered branches, manifests and locks, CI definitions, fixture/reference manifests, and tracked qualification records.

Core PR #64 candidate `d3a0bdcceaca43dd7dc8d05762524928b3293ee4` has the same tree as the integrated Core main. Its native archive, pre-merge normal and optimized CI, CT01 HTTP proof, initial post-merge failure and targeted rerun retain distinct records. Core PR #65 is still draft at `fca6a5ff790b3683a7ee23e889286bf0dfb2a6d1`, tree `791305759913a235aec493b1995ab52e13d2cc8f`. Use the live full identity where a historical sprint cell carries a different abbreviated value. [Core PR #64](https://github.com/ThorFuchs/Swift-MCP-Server/pull/64) · [Core PR #65](https://github.com/ThorFuchs/Swift-MCP-Server/pull/65)

HTTP PR #21 is still draft at `3d9d6e94945fae0729cb70c220e32f46cbeec259`, tree `b1e460d29368ca986f04460bcbac4d04622ff961`. HTTP PR #29 is still draft at `a4e56a2a79ad9ee3829533cac7902dafb7839110`, tree `1566669eb446e851ddd2ee2eca9e40ed4a2de3a2`. H1.4 passed its four-job CI, including its local SwiftNIO revert and ARM64 optimized compile. Official no-patch admission and the H3 optimized fixture link remain open. [HTTP PR #21](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/21) · [HTTP PR #29](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/29) · [H1.4 CI](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/actions/runs/46515207746)

## Coverage and qualification

| Gate | Historical scope and outstanding evidence |
|---|---|
| Core foundation | A1.2–A1.6 native baselines and partial attempts, A2.1 RED/GREEN and external qualification, B1/B2/B3 and N1–N4. B3 warning and non-gated skips remain visible. N3.1 exit 1 and its separate offline replay remain distinct. |
| Core A2.2a and A2.2b | Scoped native and pre/post-merge evidence, partial REDs, first RED build stop, GREEN1 receipt failure and GREEN2. Real provider teardown, combined/bounds gates, and the HTTP client lifecycle counterpart remain open. |
| Core A2.2c | MRTR, envelope, batch, cooperative cancellation and sampling RED/GREEN history. `C02` carries both the 61-character seed transcription and the complete 64-character digest published in the original RED receipt. Power Wave final launcher covers 505 planned executions. Native GREEN and the JSONValue authority decision remain open. |
| Core A2.2d | D1.1 diagnostic baseline, D1.2 RED, 94 focused and 848 full native executions on the same candidate, and six distinct external attempts. E3.2 ran and failed in the independent peer on integer exponent spelling. E3.1 remains a startup/storage HOLD. Corrected replay, Release, optimized CI, combined/latest-base proof and D2–D6 remain open. |
| Core A2.3 and release | Original build-blocked attempt, accepted consumer REDs, scoped GREEN1/2/3a/3b and retained REDs. GREEN3c is infrastructure HOLD despite 85 passing functional receipts because a command exited nonzero. Core #30/#31 release and fresh consumer gates remain open. |
| HTTP H1 and H2 | H1 originHash setup stop, native H1.2, H1/H2 integration CI, two-host parity, OAuth failure/correction and local-revert diagnostics. Preserve the separate Node setup HOLD, OAuth assertion failure and successful Studio full return. |
| HTTP H3–H5 and graph | H3 optimized official link failure, H4 cooperative and actual NIO boundaries, historical H5 replay and unrun H5.2–H5.4. G0 is resolution-only. G1.1 B Debug compilation stopped. G1.1-R1 B Debug ran 116 methods and 216 expanded cases, then the parser stopped. R2 full B/C and G1.2 remain pending. |
| SDK U00–U02 | Scoped Git custody review, two private bundles, source/fixture/license provenance and exact U01 scaffold. U02.1 R1 full/wire resolver PASS with mobile HOLD, and R2 resolution-only mobile PASS. Native scaffold, platform floors, minimum runtime, WASI and policy gates remain pending. |

### Custody and attribution notes

- U00-B.1 recorded 68 Core and 45 HTTP advertised refs, 19/24 anchors, 2,432/1,087 reachable objects, 948 tree entries, 687 blob rows and 194 frozen-reference hashes. Bundle hashes remain receipt data pending byte verification. The physical path and off-volume placement remain open.
- `H01` uses HTTP runner `f54ec48d182edd355b5715083d0278e8f36a42a3` on B3 transport source `c99b65a9ee7879187e6d67e9771b8daa30115502` with Core `d3a0bdcceaca43dd7dc8d05762524928b3293ee4`. Its donor document and Core PR #64 cite one archive.
- `C03` and `C-D12-FOCUSED` name different archives and digests for separate runs on the same Core tree. `C-A21-ARMS` holds RED and candidate phases in one archive. `H-B3` is one archive cited by several later receipts. Preserve these distinctions when returning a ledger.
- The two Power Wave launchers share a basename and carry different documented bytes. GraphProbe R1 and R2 share a runner-generated basename and carry different archive digests. Source links for repeat references are attached to the original record.
- Earlier native receipts often excluded build artifacts, dependency checkout bytes, raw CI logs or installed referee bytes. Seven known exclusions cover unreachable refs, historical LFS/gitlinks, local-only material, GitHub metadata and artifacts, omitted native inputs and physical/off-volume placement. The operator and maintainer resolve the applicable gaps in T02/T03. [Preservation contract](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/820861a38ff506fc4c9d3701477eb799f324b063/Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md)

## Register counts

237 records span 11 required coverage groups and 7 known exclusions. Records include whole archives, individual CI attempts, preparation artifacts and expected future returns. Aggregate record counts are metadata counts.

| Artifact kind | Records |
|---|---:|
| `diagnostic_record` | 5 |
| `future_expected_return` | 30 |
| `git_actions_artifact` | 9 |
| `git_actions_run` | 50 |
| `git_bundle` | 2 |
| `historical_return_archive` | 71 |
| `metadata_return` | 3 |
| `missing_evidence` | 3 |
| `prepared_launcher` | 40 |
| `raw_log` | 2 |
| `tracked_contract` | 8 |
| `tracked_fixture` | 4 |
| `tracked_notice` | 8 |
| `tracked_reference` | 2 |

| Qualification class | Records |
|---|---:|
| `CI_METADATA` | 49 |
| `DIAGNOSTIC` | 12 |
| `INFRASTRUCTURE_HOLD` | 5 |
| `OPEN_GATE` | 33 |
| `OTHER_EVIDENCE` | 32 |
| `OTHER_HOLD` | 15 |
| `PREPARATION` | 40 |
| `RED` | 15 |
| `SCOPED_EVIDENCE` | 36 |

## Open gates and missing evidence

| Record | Gate | Disposition | Missing evidence or decision |
|---|---|---|---|
| `C-GAP-TEARDOWN` | A2.2b.3c.1 | `NOT_RUN` | Real server provider/subscription teardown test-first witness pending. |
| `C-GAP-COMBINED` | A2.2b.3c.2 / A2.2b.3d | `NOT_RUN` | Advertised combined qualification branch contains real abrupt-teardown source. No exact native returned archive found. |
| `C-GAP-BOUNDS` | A2.2b.4 | `NOT_RUN` | Aggregate I/O/queue/resource bounds remain an independent product gate. |
| `C-GAP-HTTP-LIFECYCLE` | A2.2b.5 | `NOT_RUN` | Dedicated HTTP client physical cancellation/receiver/join counterpart remains open. CT01 external regression addresses a different gate. |
| `C-GAP-SAMPLING` | A2.2c.2d Power Wave | `NOT_RUN` | Native GREEN not run. Exact 505 planned executions. |
| `C-GAP-AUTHORITY` | A2.2c.2d JSONValue authority | `HOLD` | Frozen TypeScript versus generated JSON Schema explicit authority decision remains open. |
| `C-GAP-D2` | A2.2d D2 | `NOT_RUN` | Retained catalog/schema resource bounds gate. |
| `C-GAP-D3` | A2.2d D3 | `NOT_RUN` | Open retained-state closure item. Require exact identity, disposition, and a reviewed witness plan before admission. |
| `C-GAP-D4` | A2.2d D4 | `NOT_RUN` | Open retained-state closure item. Require exact identity, disposition, and a reviewed witness plan before admission. |
| `C-GAP-D5` | A2.2d D5 | `NOT_RUN` | Open retained-state closure item. Require exact identity, disposition, and a reviewed witness plan before admission. |
| `C-GAP-D6` | A2.2d D6 | `NOT_RUN` | Open retained-state closure item. Combined qualification and external HTTP identity acceptance remain separate recorded gates. |
| `C-GAP-D12-CI` | A2.2d D1.2 CI logs | `UNAVAILABLE_REPORTED` | CI 46166740638 macOS raw log reported BlobNotFound. Linux 377/377 was recorded. No inferred macOS failure cause. |
| `C-GAP-D12-OPT` | A2.2d D1.2 optimized CI | `NOT_RUN` | Successful required optimized CI and final latest-base qualification absent. |
| `C-GAP-GREEN3C` | A2.3.6 GREEN3c requalification | `NOT_RUN` | Exact unchanged candidate must return a clean 13-leg native run. |
| `C-GAP-RELEASE` | Core #30 / #31 | `HOLD` | Public API inventory, DocC, README/SemVer, license/SBOM, final official graph and fresh independent release-package consumer remain open. |
| `H-GAP-H14` | H1.4 official upstream graph | `NOT_RUN` | CI overlay/revert lane is diagnostic. Need applicable official versioned no-patch FIN/RST/TLS evidence and retained raw logs. |
| `H-GAP-H3` | H3 official optimized backend link | `HOLD` | Successful unchanged official 0.5.0 optimized server fixture link is missing. Prior attempts remain evidence. |
| `H-GAP-H4-COOP` | H4.1 cooperative write boundary | `NOT_RUN` | Test-only cooperative pre-write witness prepared. Native controls are unrun on the pinned candidate. |
| `H-GAP-H4-NIO` | H4 actual NIO write suspension | `NOT_RUN` | Physical response-head/static-write suspension, timeout, exact cancellation and listener recovery gate unrun. |
| `H-GAP-H52` | H5.2 exact SDK scenario set | `NOT_RUN` | Run exact public SDK named scenarios and required warning/skip rules in both modes. |
| `H-GAP-H53` | H5.3 native exact referee set | `NOT_RUN` | Fresh pinned exact-set server/client required and applicable extension witnesses in Debug/Release pending. |
| `H-GAP-H54` | H5.4 fresh external versioned consumer | `NOT_RUN` | Real Swift 6.4.2 resolution/link/runtime of all four products, TLS trust, OAuth/PKCE, Tools/Resources/Prompts and joined lifecycle unrun. |
| `H-GAP-RELEASE` | HTTP #14 immutable integrated release | `HOLD` | Official semver graph with immutable Core, compatibility docs, public symbols, SBOM/licenses and release consumer unadmitted. |
| `H-GAP-G11R2` | G1.1-R2 | `NOT_RUN` | New parser and same G0 overlays prepared. Full B/C Debug/Release and both fixture legs still pending. |
| `H-GAP-G12` | G1.2 | `HOLD` | Referees, independent N3.2 and A2.2a witnesses pending on the G1.1-admitted exact graph. |
| `H-GAP-D12-E33` | A2.2d D1.2e E3.2.1 / E3.3 | `NOT_RUN` | Corrected existing-workspace launcher, native Debug replay and full external/Release results unrun. |
| `S-GAP-RAW` | U00-B.2 private raw custody | `HOLD` | Existing historical receipts still require selected-root byte verification. No current local archive, bundle or raw-log custody claim. |
| `S-GAP-ADMISSION` | U00-B.3 admission | `HOLD` | Off-volume, physical placement, unavailable and local-only material retention remain T03 decisions. |
| `S-GAP-U01` | U01 / S01-T04 exact native scaffold | `NOT_RUN` | Fresh exact scaffold manifest dump, Debug/Release build and checker positive/negative controls preplanned. |
| `S-GAP-UBUNTU` | U01 / S01-T05 Ubuntu scaffold | `NOT_RUN` | Ubuntu ARM64 and x86_64 scaffold execution and admitted toolchain/image policy pending. |
| `S-GAP-CI-POLICY` | U01 / S01-T06 CI policy | `HOLD` | Private runner registration and workflow dispatch require explicit authorization. |
| `S-GAP-FLOOR` | U02.1 PA04/PA05, minimum runtime and WASI | `NOT_RUN` | PA04 mobile and PA05 desktop witnesses, minimum OS/device, Ubuntu, and WASI proofs remain separate from resolver evidence. |
| `H-RAW-H14` | H1.4 private CI runner return | `UNAVAILABLE_REPORTED` | Runbook describes runner-local return. CI has zero publicly listed Actions artifacts. Obtain exact retained return identity or record missing in T02. |

### Incomplete archive and log identity

| Record | Name or identity | Undocumented fields |
|---|---|---|
| `H02` | http-h1-9l6enh_w.tar.gz | expected size bytes |
| `H03` | HTTP-RC1-G0-return.tar.gz | expected size bytes |
| `H04` | HTTP-RC1-G1.1-return.tar.gz | expected size bytes |
| `H05` | HTTP-RC1-G1.1-R1-return.tar.gz | expected size bytes |
| `H-H1-ORIGIN` | http-h1-540jshab.tar.gz | expected size bytes, expected sha256, donor commit/tree |
| `H-H2-OAUTH-RED` | studio-full-7ed6fc14ff86-20261123T084541Z-aZ5RQ5.tar.gz | expected size bytes, expected sha256 |
| `H-H2-OAUTH-GREEN` | studio-full-a4fad1c955f6-20261123T092740Z-qpFf1X.tar.gz | expected size bytes |
| `H-PARITY-PR20` | Swift-MCP-Studio-Diagnose-20261122-222023.txt | expected size bytes, expected sha256 |
| `H-PARITY-MACBOOK` | Operator-assigned | filename, expected size bytes, expected sha256 |
| `H-PARITY-STUDIO` | Operator-assigned | filename, expected size bytes, expected sha256 |
| `H-PARITY-STUDIO-NODE` | Operator-assigned | filename, expected size bytes, expected sha256 |
| `H-OAUTH-FOCUSED` | Operator-assigned | filename, expected size bytes, expected sha256 |
| `H-A21-PREFLIGHT` | core-a21-http-z1mh7ojm.tar.gz | expected size bytes, expected sha256 |
| `C-A12-STUDIO` | SwiftMCP-Core53-Studio-20261123T194742Z.tar.gz | expected size bytes, expected sha256, donor commit/tree |
| `C-A14-STUDIO` | SwiftMCP-Core53-A14-Studio-20261124T082850Z.tar.gz | expected size bytes |
| `C-A15-STUDIO` | SwiftMCP-Core53-A15-Studio-20261124T085306Z.tar.gz | expected size bytes |
| `H-NIO-EXCEPT` | SwiftNIO-EXCEPT.tar.gz | expected size bytes, donor commit/tree |
| `H-NIO-KQUEUE1` | SwiftNIO-KQueue-Proof-20261123T154814Z.tar.gz | expected size bytes, expected sha256, donor commit/tree |
| `H-NIO-KQUEUE2` | SwiftNIO-KQueue-Proof-20261123T160626Z.tar.gz | expected size bytes, donor commit/tree |
| `H-REFEREE-UPSTREAM-RETURN` | conformance.tar.gz | expected size bytes, donor commit/tree |

## Static checks

Run from the SDK task checkout. Donor arguments point to read-only Git object stores with the necessary advertised and historic commits. The validator uses Python's standard library and local Git reads.

```sh
python3 Docs/Release/S01/validate-evidence-custody.py --self-test \
  --git-core /path/to/core.git --git-http /path/to/http.git
python3 Docs/Release/S01/validate-evidence-custody.py --operator-list
git diff --check
```

- **PASS** Inventory structure, exact seed retention, record IDs, repository roles, SHA/tree fields, pinned Git/receipt locators, SHA-256 and size types, aliases and duplicate bytes, gate coverage and known exclusions.
- **PASS** 127 repository/commit/tree pairs and 43 pinned Git paths against local object stores. GitHub receipt and CI metadata were read separately. A locatable link and documented digest establish provenance for T02.
- **PASS** 15 validator rejection controls covering duplicate JSON fields and IDs, unexplained gaps, mismatched identities, unsafe or unverified attribution, missing required coverage and false custody claims.
- **PASS** Report and handoff reconciliation, 135-entry operator lookup export, and whitespace/diff check. Environment Python 3.9.6, Git 2.54.0 (Apple Git-157), macOS 27.3 ARM64. Donor inputs were temporary bare Git clones with additional exact object fetches.
- **NOT_RUN** Native builds, test/runner dispatch, historical launcher execution, private archive copy, raw-byte custody verification and any release action.

After independent T01 review, the next dependency-ready work is **S01-T02** once the operator supplies approved private roots. The acceptance decision remains with the independent reviewer and maintainer.
