# S01-T02 operator handoff

**Execution class** `OPERATOR_REQUIRED + REVIEW_REQUIRED`
**Entry** S01-T01 independent review and maintainer/operator confirmation of the private roots.
**Scope** Reopen and independently verify retained evidence under the [U00-B.2 preservation contract](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/820861a38ff506fc4c9d3701477eb799f324b063/Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md).

## Operator-supplied roots and files

| Root ID | Operator supplies |
|---|---|
| `STUDIO_NATIVE` | Exact approved Studio return-package or raw-log directory on the selected private mounted volume |
| `MACBOOK_NATIVE` | Exact approved MacBook archive directory for the two-host parity records, where available |
| `PRIVATE_RETURNS` | Exact private collection directory for known uploaded return packages and separately retained launchers |
| `PRESERVATION` | Exact U00-B.1 output directory containing `u00b-return.tar.gz` and the designated `custody/core.bundle` and `custody/http.bundle` files |
| `CI_PRIVATE` | Exact directory for already retained runner-local exports, with run, attempt and job mappings |

Root paths are pending. Leave unused root IDs unassigned. Record the volume or device identifier in the private ledger. Resolve only operator-supplied relative file paths or explicitly named directories and exact basenames within those directories. For renamed or unnamed returns, the operator supplies each candidate path individually. A home directory, entire mounted volume or general backups directory is too broad.

## Exact lookup input

Use the [inventory JSON](evidence-custody-inventory.json) as the expected-value source and generate the complete operator lookup list from the reviewed checkout. This command reads repository metadata only.

```sh
python3 Docs/Release/S01/validate-evidence-custody.py --operator-list
```

Each row provides its stable ID, original or runner-generated basename when known, documented byte count and SHA-256, pinned candidate identities and evidence locator. Use the full digest, including all 64 hexadecimal characters. Null fields identify values the operator must corroborate.

| Record | Exact basename | Expected bytes | Expected SHA-256 |
|---|---|---:|---|
| `C02` | `core-a22c2d-r2-red-k7xCzRRv.tar.gz` | 146,030 | `c076bdaa54f749f3dd3d83c4089e167cbea4f8a5d7df726ee9d1a7b0df2ab933` |
| `C05` | `core-a236-skills-manifest-green3c-vXQcuzLf.tar.gz` | 121,132 | `eab5107f218c746070c10ba5efec079b74484801ccad70023a844565d9f42021` |
| `S-GIT-RETURN` | `u00b-return.tar.gz` | 207,675 | `22fd1c450a65d462e0c7ef6814215319406a7f8857ca3fb8b793718d1bab724b` |
| `S-GIT-BUNDLE-C` | `core.bundle` | 2,477,156 | `3ff4a3b783d55dc6600d73caf6d01fb8ea14b3b788fd29fbd879c0e16cf64b11` |
| `S-GIT-BUNDLE-H` | `http.bundle` | 564,970 | `5708dde98791c56d5dd340677f2234fbec3f3aaccdd3557b531c6f08c7d0cc9c` |
| `S-R1-RETURN` | `u02-1-return.tar.gz` | 31,563 | `db58c9c42ab88f0b4f1467380b22a6bf539304c61ce224b10fff1d2d9c619046` |
| `S-R2-RETURN` | `u02-1-return.tar.gz` | 15,065 | `e6494b250e44369dce8fa6adedb8f0db8abbc0a7b47f7faf20af28f10ef5c3c4` |
| `C-L-POWER-DRAFT` | `mcp-a22c2d-power-wave-green-studio.sh` | 70,684 | `3054cd1641e70e9d060b2477760e0c3c58a4d7f34be8160c67b5adb877bf4d09` |
| `C-L-POWER-FINAL` | `mcp-a22c2d-power-wave-green-studio.sh` | 70,993 | `eb75b7e97ba4b9da3e6122c865b8108adc13b704caba07674d9a44ff17c1edc9` |

### Resolve these records explicitly

- Identify `H-PARITY-MACBOOK`, `H-PARITY-STUDIO`, `H-PARITY-STUDIO-NODE` and `H-OAUTH-FOCUSED` by source, host/leg, stage exits and the exact local filenames. T02 needs operator-provided paths and the original receipts. The three parity executions share one HTTP source commit.
- Recover expected digests or record no authoritative comparison for `C-A12-STUDIO`, `H-H1-ORIGIN`, `H-H2-OAUTH-RED`, `H-A21-PREFLIGHT` and the two private HTTP transcripts. Preserve the `(1)` suffix for `C-CANCEL-RED` and `C-TASKS-GREEN3B`. Use a renamed file only after digest and provenance checks.
- Corroborate `H-H1-ORIGIN`'s initial source from the archive before assigning a commit/tree. For `H03`–`H05`, reconcile the exact disposable policy and overlays against the tracked base, Core arm and archive receipts. Their tracked HTTP base does not identify a standalone overlay tree.
- Resolve `H-RAW-H14` using the private CI output for run `46515207746`, attempt 1, conservative job `142201773523`. GitHub listed no uploaded artifacts. For Core run `46166740638` attempt 1, preserve the `BlobNotFound` report for macOS job `141045843534` and request retained raw bytes. Preserve the first Core post-merge attempt `46193913838/attempts/1` separately from attempt 2. Use run/attempt/job or artifact ID for any operator-retained export.
- Ask the author/operator for the exact `H-L-D12-E33` launcher if still retained. Its historical attachment reference was session-local. The immutable adapter source is linked in the register. Compare both Power Wave launcher digests before attribution and identify the superseded draft explicitly.
- Identify missing private logs, omitted executable/referee bytes, local-only material, historical LFS payloads or submodule stores as distinct gaps. Hand physical placement and off-volume redundancy to S01-T03.

## Proposed read-only verifier and output contract

1. Bind the input to the reviewed SDK commit/tree and inventory SHA-256. Take an explicit mapping of stable record ID to approved root ID and one or more exact relative paths. For CI, bind the original run ID and attempt plus job or artifact ID. Resolve each path within its root and open regular files read-only, rejecting traversal, symlinks, special files and changed mount/file identities. A redundant copy may share an original digest with the primary. Keep its custody location as a separate observation of the same record.
2. Stream each opened file through SHA-256 and count bytes. Compare file identity, size and timestamps from open to EOF, and check the recorded size and digest independently. Record conflicts, refusals or errors before the next row. If two files claim a basename, compare both digests. A single file without a documented expected digest gets an observed digest and a pending identity decision. An observed hash becomes an authoritative expected value only after an original receipt and independent review establish the association.
3. For an admitted archive-byte match, inspect receipt/manifest headers and named provenance members read-only. Bound sizes and member counts. Reject duplicate member names, unsafe paths and link/device entries. Record legacy layout exceptions for review rather than silently skipping members. Preserve the recorded qualification, source and stage exits unchanged. Archives and launchers are evidence input and are never executed. Original containers and raw logs stay in private storage.
4. Save the private output to an operator-approved new location. Emit one result per record/path mapping, plus a result for each requested ID without a path. Keep file operations and any subsequent custody copy as separate operator decisions. Retain all observations, including mismatches and partial results.

The result ledger carries `schema`, UTC time, verifier version, input SDK commit/tree, inventory SHA-256, operator confirmation and root volume IDs. Each result carries `record_id`, root ID, private relative path, artifact kind and historical disposition, expected and observed size/SHA-256, before/after identity, source receipt locator, Git candidate/related identities, member verification status, raw log/exit coverage, error detail and decision. Report one of `MATCH`, `OBSERVED_UNBOUND`, `MISSING`, `AMBIGUOUS`, `MISMATCH`, `UNAVAILABLE` or `NOT_APPLICABLE`. A digest match still leaves omitted logs or underlying binaries as explicit coverage gaps. A zero verifier exit requires all requested byte checks to match or be explicitly classified as inapplicable. Use nonzero for an incomplete or failed comparison and preserve the ledger.

Return a small redacted ledger and exact counts by decision, with the ledger filename, bytes and SHA-256. The reviewer packet omits physical paths, host serials, raw logs, credentials and executable content. T03 receives explicit decisions needed for missing custody, historical LFS/gitlinks, local-only evidence and independent off-volume placement. U01 remains its own exact-tree qualification.

## Verifier implementation and synthetic controls

The SDK verifier is prepared for operator use after independent T01 admission and explicit root confirmation. The operator checks that the linked Control Tower receipt actually admits the exact T01 commit and tree. The verifier checks the receipt locator's form, the local Git tree and the SHA-256 of the inventory bytes read directly from that Git object. It performs no network lookup.

Run the synthetic suite without private input using Python 3.9 or later.

```sh
python3 -B Docs/Release/S01/test-verify-evidence-custody.py
```

Author the private plan with the exact selected paths and declared volume/device identities. The snippet below uses fictional paths, hashes and identities. Substitute the actual values from the admitted inventory and the operator's confirmation. Use `stat -f %d /canonical/approved/root` on macOS or `stat -c %d /canonical/approved/root` on Linux for the device number. A volume ID is an independently recorded operator identifier, separate from the local device number.

```json
{
  "schema": "rc1-t02-plan-v1",
  "operator_confirmed": true,
  "admission": {
    "commit": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    "tree": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
    "receipt": "https://github.com/ThorFuchs/Swift-MCP-SDK/pull/11#issuecomment-1"
  },
  "inventory_sha256": "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
  "roots": {
    "PRESERVATION": {
      "path": "/canonical/approved/preservation-run",
      "device": 123,
      "volume_id": "operator-recorded-private-identifier"
    }
  },
  "requested_ids": ["S-GIT-RETURN", "S-GIT-BUNDLE-C", "S-GIT-BUNDLE-H"],
  "bindings": [
    {"record_id": "S-GIT-RETURN", "root_id": "PRESERVATION", "path": "u00b-return.tar.gz", "format": "tar.gz"},
    {"record_id": "S-GIT-BUNDLE-C", "root_id": "PRESERVATION", "path": "custody/core.bundle"},
    {"record_id": "S-GIT-BUNDLE-H", "root_id": "PRESERVATION", "path": "custody/http.bundle"}
  ]
}
```

Use one exact relative path per binding. Add `rename_reason` for renamed originals. Archive bindings declare `tar`, `tar.gz` or `zip`. Supply `members` as exact provenance-member paths mapped to documented digests or null to record an observed digest. CI artifacts use a `ci` object with `run_id`, `attempt` and `artifact_id`. A linked private CI job return uses `job_id` instead. Explicitly include missing record IDs in the requested set. With no file mapping, an optional `record_decisions` object keys documented `UNAVAILABLE` or `NOT_APPLICABLE` entries by record ID. Each entry supplies `decision`, `reason` and `locator`. An unmounted root is unavailable. An absent mapped file under a confirmed root is missing. Keep the requested set in the private ledger so reviewers can detect a partial wave.

```sh
python3 -B Docs/Release/S01/verify-evidence-custody.py \
  --sdk-git /canonical/sdk-checkout \
  --plan /canonical/private/operator-plan.json \
  --private-ledger /canonical/private/reviewer-work/s01-t02-ledger.json
```

The output path must be new and outside all evidence roots. Private output is created with mode 0600. Standard output contains per-ID status and hashes, the ledger byte count/SHA-256 and the exact inventory provenance. Exit 0 means the requested comparisons passed, 1 means incomplete or refused comparisons with a ledger, and 2 means setup or ledger failure. Check archive header/member status separately from byte agreement. Inspect the intended provenance member contents independently in private for source, raw-log and exit coverage. Legacy, unsupported, oversized or inaccessible artifacts stay open for operator review. The declared container and decoded limits constrain header inspection. Raw file hashing streams without those container limits.

Authoring validation was synthetic only. Twenty-one controls passed, covering exact and unbound bytes, size and digest mismatch, absent files, symlinks, traversal, FIFO, mutation and mount identity, hard-link attribution, malformed or oversized archives, required members, CI binding, Git identity, private permissions and overwrite refusal. No private roots were opened.
