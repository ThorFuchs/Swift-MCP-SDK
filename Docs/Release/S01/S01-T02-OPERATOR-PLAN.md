# S01-T02 consolidated operator plan

> Historical preparation snapshot: see [current integration and custody status](../../Migration/FirstIntegration/ASSURANCE-CONSOLIDATION.md) before using its status or sequencing statements.

**Execution class** `OPERATOR_REQUIRED + REVIEW_REQUIRED`. **Disposition** `PREPARED_NOT_RUN`. Applies to the independently reviewed 237-record inventory. The maintainer admitted the T01 metadata in the Codex session, recorded in the [admission note](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12#issuecomment-7440117429). The operator confirmed the preservation root and first-wave mappings in the Codex session. The confirmed root was unavailable on this host during the initial read-only open. The canonical private path remains in the operator session. [T01 independent review](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/11#pullrequestreview-6203632835) · [T02 execution conditions](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/13#pullrequestreview-6203632982)

## Entry and root confirmation

1. Use the recorded maintainer T01 admission receipt and verify its stated in-session authority, exact accepted scope, reviewed commit `4b5ca6e24b51b7f24ae127f541594ffc10ae5a26` and tree `073a71e94e2d4e4c20c02116310aafe10716ee84`. Bind the Git blob `974a73b62a525977157e96f5235367a8e4f53d0d` and inventory SHA-256 `7e678b6a2556dd06feac7b6be1293961564c22383eb4319e0baf1557ec87b428`. If main was squash-integrated, record its actual commit/tree and prove the same inventory bytes. Keep the reviewed candidate identity in the verifier plan. The verifier checks the locator's form and exact local Git bytes. An independent operator/reviewer checks the receipt's authority.
2. Confirm the root is mounted and available, then bind its device number and private volume identifier for the wave. `PRESERVATION` is the proposed first root. Later permitted root IDs are `STUDIO_NATIVE`, `MACBOOK_NATIVE`, `PRIVATE_RETURNS` and `CI_PRIVATE`. Each denotes an operator-selected artifact directory with explicit relative file mappings. No default root, recursive search or inference from a historical host path. Obtain the selected directory's device number with `stat -f %d` on macOS or `stat -c %d` on Linux, only after confirmation.
3. Identify the exact member names and expected digests where documented before executing archive checks. Select source/provenance, stage or command status, manifest and integrity receipts as available. An operator privately examines their actual commit/tree, toolchain, raw-log, exit and historical-disposition evidence. Explicitly record missing, omitted and withheld evidence. Member hashes and header validation alone establish byte and layout facts.
4. Schedule a short, explicit wave and a private output file outside the selected evidence roots. Start with one root and the three preservation artifacts below. For later waves choose a small bounded set and known byte budgets. The optional per-file `max_bytes` rejects oversized inputs before streaming and keeps the remaining rows eligible. Split slow files into separately scoped waves. Preserve all prior ledgers and any recoverable partial results.

## First wave

| ID | Exact relative path under confirmed preservation-run output | Bytes | SHA-256 |
|---|---|---:|---|
| `S-GIT-RETURN` | `u00b-return.tar.gz` | 207675 | `22fd1c450a65d462e0c7ef6814215319406a7f8857ca3fb8b793718d1bab724b` |
| `S-GIT-BUNDLE-C` | `custody/core.bundle` | 2477156 | `3ff4a3b783d55dc6600d73caf6d01fb8ea14b3b788fd29fbd879c0e16cf64b11` |
| `S-GIT-BUNDLE-H` | `custody/http.bundle` | 564970 | `5708dde98791c56d5dd340677f2234fbec3f3aaccdd3557b531c6f08c7d0cc9c` |

For the metadata archive select `review/SHA256SUMS.json`, `review/receipt.json`, `review/commands.json`, `review/core-snapshot.json` and `review/http-snapshot.json`. These names come from the pinned preservation writer. Confirm the members and consult their manifest hashes in the returned copy. If their names or receipt association cannot be confirmed, record the missing or unbound evidence for a later targeted decision. For the two bundles, use raw byte comparison. The earlier logical restore review is separate from this hash wave and from T03's failure-domain decision. A complete first wave requests exactly three IDs and leaves 132 lookup IDs unrequested.

## Full coverage and remaining decisions

The [coverage plan](S01-T02-COVERAGE-PLAN.json) assigns every inventory ID to one group. Treat it as the master accounting ledger for all waves. The [pinned inventory](evidence-custody-inventory.json) supplies exact filenames, expected digests and sizes, aliases, candidate identities and evidence locators. Continue to record RED/HOLD and prepared items with their existing dispositions.

| Scope | Record accounting |
|---|---|
| Byte lookup population | All 135 IDs in the five lookup groups. Every requested ID must appear in its wave ledger. Every unrequested ID remains pending. |
| Inventory entries outside byte lookup | 102 run, tracked-reference/contract and future-gate entries listed separately. Metadata and future native gates remain traceable without assigning a fabricated private artifact. |
| Redundant or renamed local copies | Compare exact digest and receipt association. Track separate paths as observations of one record. Same basename alone has no authority, including both Power Wave launcher revisions and the two U02.1 returns. |
| Unknown digest, original name or source | Use the explicit per-ID gaps in the coverage plan. Keep observed bytes `OBSERVED_UNBOUND` until reviewed and associated with the original. Initial H1 provenance and parity/log attempts need operator corroboration. |
| CI and raw-log custody | Bind actual artifact/run/attempt/job IDs. Preserve the PR #65 macOS `BlobNotFound` and H1.4 runner-local return gaps. Confirm any retained private exports explicitly. Route expired/unavailable logs or omitted binary/dependency evidence to T03. |
| Scope-only or non-recoverable record | Keep unresolved with reason and reviewer locator. `NOT_APPLICABLE` requires actual independent reviewer approval before entering the private plan. The verifier checks locator syntax. Local absence or convenience alone cannot exclude a required record. |
| Physical custody, historical LFS/gitlinks, local-only evidence | Hand off exact record/path/reference scope and evidence to T03 for preservation or explicit exclusion. Physical placement and off-volume residual risk are operator/maintainer decisions. |

## Run and return

Construct a private JSON plan with `schema: rc1-t02-plan-v1`, `operator_confirmed: true`, `admission` fields `commit`, `tree` and `receipt`, `inventory_sha256`, `roots`, `requested_ids` and `bindings`. Root entries contain `path`, integer `device` and `volume_id`. Each binding declares `record_id`, `root_id` and exact relative `path`. Use `rename_reason` when needed, `max_bytes` for the operator budget, and both `format` and nonempty `members` for archive mappings. Member keys are relative names; for tar entries with a leading `./`, use the name without that single prefix. The private ledger records both the canonical name and the decoded archive member name. A tar root directory `.` is accepted only as a unique, empty directory. Traversal, links, devices, sparse tar members, duplicate canonical names and repeated prefixes remain invalid; ZIP path rules are unchanged. Values are documented SHA-256 or null for observation. CI metadata maps `run_id`, `attempt`, and `artifact_id` or `job_id` when applicable. Optional `record_decisions` entries supply `decision`, `reason` and `locator` for an unmapped `UNAVAILABLE` or independently approved `NOT_APPLICABLE`.

```sh
python3 -B Docs/Release/S01/verify-evidence-custody.py \
  --sdk-git /confirmed/sdk-checkout \
  --plan /confirmed/private/operator-wave.json \
  --private-ledger /confirmed/private-output/s01-t02-wave-ledger.json
```

Exit 0 applies only to the requested byte comparisons, with explicit approved exclusions where applicable. Exit 1 retains an incomplete comparison ledger. Exit 2 requires checking setup and output state before retrying. Keep every attempt and return redacted scope, results, denied/missing/ambiguous/unbound IDs, semantic review status, private ledger basename, byte count and hash. Carry forward requested **and unrequested** sets across waves and reconcile the union with all 135 lookup IDs at T03. No raw archive, physical path, credential, destructive cleanup, automatic discovery or evidence execution is in this plan.
