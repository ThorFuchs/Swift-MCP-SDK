# M01 preservation and scaffold operator packet

> Historical preparation snapshot: see [current integration and custody status](../../Migration/FirstIntegration/ASSURANCE-CONSOLIDATION.md) before using its status or sequencing statements.

**Status** `PREPARED_NOT_RUN`. T01 successor `4b5ca6e24b51b7f24ae127f541594ffc10ae5a26`, tree `073a71e94e2d4e4c20c02116310aafe10716ee84`, passed independent metadata review and received maintainer admission in the Codex session. The operator confirmed the first-wave root and mappings. The root was unavailable on the execution host, so private verification remains pending availability. [Admission note](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12#issuecomment-7440117429)

## S01-T03 preservation admission decision

**Class** `OPERATOR_REQUIRED + MAINTAINER_DECISION + REVIEW_REQUIRED`.

Use the T02 ledger bound to the admitted inventory. Quote its filename, byte count and SHA-256, selected-scope IDs, each missing/ambiguous/mismatching record and each still-unreviewed provenance member. The operator keeps original private locations and evidence. Carry the prior U00-B.1 scoped Git return forward at its exact identity. Its metadata-only review counted 19 Core and 24 HTTP anchors, and it did not independently verify the retained bundle bytes or the physical volume. [Preservation contract](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/820861a38ff506fc4c9d3701477eb799f324b063/Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md)

| Decision | Required evidence | Owner |
|---|---|---|
| Completeness of T02 custody | Reconcile the union of wave ledgers to all 135 lookup IDs and keep the 102 non-lookup inventory entries traceable. Retain every partial wave, unrequested ID, matched original, RED/HOLD, unresolved provenance member and missing or expired CI item. An observed unbound digest needs a specific review and receipt association. | Operator + independent reviewer |
| Historical LFS and gitlink scope | Inspect the reviewed Git object inventories and named historical refs for LFS pointers and gitlink modes. For each hit record the commit/path/blob or referenced commit, matching retained payload/repository evidence, or explicit exclusion. The audited main snapshots reported none. | Operator + maintainer |
| Local-only and omitted evidence | List the exact named material declared by owners, including inaccessible refs, worktrees, attachments, logs and omitted dependencies/binaries as applicable. Record expected retention, availability and an explicit decision for each material gap. | Owner + maintainer |
| Physical and off-volume custody | Record primary and independent off-volume failure domains in the private control ledger. Compare repeat hashes and record a restore witness or a written residual-risk decision for absence of independent redundancy. Multiple APFS volumes on one device alone do not prove separate failure domains. | Operator + maintainer |
| U00-B.3 | Exact Git and T02 ledger identities, signed/reviewed exclusion and physical custody decisions, independently recorded disposition and scope. | Control Tower |

Suggested decision return fields are `record_id`, `category`, `evidence_locator`, `present_or_excluded`, `accepted_scope`, `owner`, `decision`, and `follow_up`. The top-level return records scope, exact candidate(s), private ledger digest, reviewed exclusions, approval locator and next gate. Return HOLD while a required ledger, exception or decision is absent. This packet authorizes no copy or cleanup.

When a wave repeats a record, cite both ledger hashes and record the disposition of each original observation before selecting a reviewed aggregate status. Preserve `UNAVAILABLE`, `MISSING`, `AMBIGUOUS`, `MISMATCH` and `OBSERVED_UNBOUND` independently. An exclusion requires an explicit independent review locator and the applicable maintainer preservation/risk decision. Keep unrequested IDs pending. Check actual stage/exit, exact source and omitted input provenance separately from byte match. An isolated wave exit 0 does not close T02 or admit U00-B.3. [T02 consolidated plan draft](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/13)

## S01-T04 exact U01 native scaffold preparation

**Class** `OPERATOR_REQUIRED + REVIEW_REQUIRED`. Entry is U00-B.3 admission and an explicitly reserved and authorized physical Mac Studio slot. Confirm architecture, selected Swift executable and full version, OS build, Xcode/SDK, active runner/build processes, volume and actual available bytes. Use fresh private storage and isolated build scratch paths. Retain the workspace and evidence on success or failure.

| Input | Exact identity |
|---|---|
| SDK PR #2 scaffold | `f662faf1123825da700bd872239db6b8e072747a`, tree `893701f4615241c6342f50377a624003a0bc93a3` |
| Scaffold manifest | `Package.swift`, blob `56df05f76463998eda8aae0dfa0ca46ea292f6d9` |
| Scaffold checker source directory | `Tools/ScaffoldCheck`, Git tree `9d1a5fd4127326de168fab72b7a20d204325d5a5` |
| Apple operator lane | Apple Swift 6.4.2, Darwin ARM64; record complete compiler and host identity |

Use an operator-selected fresh detached checkout of the exact PR #2 source, no hooks or source edits; capture the three Git identities above and full porcelain status before and after. Store tracked source and manifest/metadata hash lists before and after and show equality. The SDK manifest declares Swift tools 6.4, language mode 6, macOS 15, iOS 18, one tooling executable `sdk-scaffold-check` with target `SDKScaffoldCheck`, zero external dependencies and no committed lock. Verify those fields from the actual dump. This proof targets the metadata scaffold executable. [Exact scaffold contract](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/f662faf1123825da700bd872239db6b8e072747a/Docs/Release/U01-SCAFFOLD.md)

Run each stage with stdout/stderr redirected to its own private file, record argv and the actual process exit, avoid piping away exit status, and mark stages skipped after a failed prerequisite explicitly. The commands below run from the exact checkout. Set `OUTPUT` and `SCAFFOLD` to separate existing, canonical private output and checkout roots.

```sh
swift --version
xcodebuild -version
xcrun --sdk macosx --show-sdk-version
sw_vers
uname -m
git rev-parse HEAD 'HEAD^{tree}' HEAD:Package.swift HEAD:Tools/ScaffoldCheck
git status --porcelain=v1 --untracked-files=all
swift package --scratch-path "$OUTPUT/dump" dump-package
swift build --scratch-path "$OUTPUT/debug" -c debug --product sdk-scaffold-check
swift run --scratch-path "$OUTPUT/debug" -c debug --skip-build sdk-scaffold-check "$SCAFFOLD"
swift build --scratch-path "$OUTPUT/release" -c release --product sdk-scaffold-check
swift run --scratch-path "$OUTPUT/release" -c release --skip-build sdk-scaffold-check "$SCAFFOLD"
```

Debug and Release each require exit 0 and exactly one `PASS_U01_SCAFFOLD_METADATA donors=2 entries=948 products=20 external_control_pins=28 planned_deltas=5`. The checker also emits its `NOT_EVALUATED` line. Capture the binary path from the same scratch configuration with `swift build --scratch-path … -c … --show-bin-path` and hash the emitted executable before and after controls. Run the exact executable against each of the six separate disposable input roots generated below. A negative case requires exit 1, the named `FAIL_U01_SCAFFOLD_METADATA` message and absence of the PASS marker.

| Case directory | Change in copied metadata | Expected diagnostic suffix |
|---|---|---|
| `duplicate-product` | Replace final product with a copy of the first product. Preserve count. | `product registry mismatch` |
| `missing-product` | Remove the final product. | `product registry mismatch` |
| `wrong-platform` | Change `platform_contract.macos` to `99.0`. | `platform contract mismatch` |
| `wrong-manifest-blob` | Change Core's `manifest_blob` to a different valid 40-hex value. | `manifest receipt mismatch` |
| `wrong-control-pin` | Change the first `control_pins` revision to a different valid 40-hex value. | `control graph is not exact donor projection` |
| `unplanned-delta` | Replace the first `planned_deltas` identity with `synthetic-unplanned`. | `dependency delta inventory mismatch` |

```sh
python3 -B - "$SCAFFOLD" "$OUTPUT" <<'PY'
import copy, json, sys
from pathlib import Path
src, output = (Path(arg).resolve(strict=True) for arg in sys.argv[1:])
assert src != output and src not in output.parents
product = "Docs/Architecture/products.json"
inventory = "Docs/Migration/donor-inventory.json"
graph = "Docs/Architecture/dependency-plan.json"
paths = [product, inventory, graph, "Docs/Migration/Inventory/core-tree.json",
         "Docs/Migration/Inventory/http-tree.json"]
original = {p: (src / p).read_bytes() for p in paths}

def delta(name, path, edit):
    root = output / name
    root.mkdir(mode=0o700, exist_ok=False)
    value = json.loads(original[path])
    edit(value)
    for p, data in original.items():
        dest = root / p
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes((json.dumps(value, indent=2) + "\n").encode() if p == path else data)

def alternate(old):
    return "0" * 40 if old != "0" * 40 else "1" * 40

delta("duplicate-product", product, lambda d: d["products"].__setitem__(-1, copy.deepcopy(d["products"][0])))
delta("missing-product", product, lambda d: d["products"].pop())
delta("wrong-platform", product, lambda d: d["platform_contract"].update(macos="99.0"))
delta("wrong-manifest-blob", inventory, lambda d: d["donors"][0].update(
    manifest_blob=alternate(d["donors"][0]["manifest_blob"])))
delta("wrong-control-pin", graph, lambda d: d["control_pins"][0]["state"].update(
    revision=alternate(d["control_pins"][0]["state"]["revision"])))
delta("unplanned-delta", graph, lambda d: d["planned_deltas"][0].update(identity="synthetic-unplanned"))
assert all((src / p).read_bytes() == data for p, data in original.items())
PY
```

Archive the private stage ledger and raw logs in a fresh path with their hashes, exact compiler/runtime and source identity, named results, dependency status (zero declared dependencies, no new lock), before/after integrity and overall process status. Return only redacted metadata and archive name, byte count and SHA-256. A checkout change, unexpected generated pin, stage exit differing from its contract, missing witness, storage or integrity failure is HOLD.

### S01-T05 and S01-T06

- **T05** Reuse the same pinned source, manifest, native Debug/Release, positive and negative contracts separately on admitted Ubuntu ARM64 and x86_64. Capture distribution, image digest, named runner and exact qualified toolchain. Propose Ubuntu 24.04 LTS per S02 and keep the exact image/toolchain pending. Record the workload's authorization before any hosted run.
- **T06** Obtain an explicit decision for a private SDK workflow, physical host/runner ownership, label and architecture routing, serialization, least-privilege read-only checkout, untrusted PR policy, logging/secret boundary and spending. The existing [CI plan](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/f662faf1123825da700bd872239db6b8e072747a/Docs/Release/CI-PLAN.md) lists the final profile matrix. This packet adds no workflow.

## SDK stack reconciliation

PR #2's exact scaffold remains the historical U01 test subject. The Control Tower planning docs from PR #9 and the custody packet from PR #11 live on their own histories. After admission, create a new integration review branch from accepted main, preserve both documentation histories and explicit source/metadata path mapping, resolve overlapping README and roadmap changes by retaining their accepted content, and show the fresh exact candidate diff and scoped revalidation. Inventory the unique commits in stacked PRs #2–#8 and apply only accepted deltas as their gates permit. Original branch heads remain intact. Evidence on the historical scaffold does not qualify an integration tree by itself.

**Preparation evidence** The six mutations were checked against the five immutable metadata inputs in a disposable local scratch directory. The shell blocks were syntax-checked. Apple/Ubuntu qualification, negative execution through Swift, runner approval, T02 private custody and T03 admission are `NOT_RUN`.
