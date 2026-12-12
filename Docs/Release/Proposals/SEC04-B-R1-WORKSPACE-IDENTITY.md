# SEC04-B-R1 — local workspace manifest identity recovery

**SOURCE_RECOVERY / RUN_002_NOT_RUN / SECURITY_HOLD / RC1_HOLD**

## Run 001 operator witness

Source `03824813d6fac67ce99533dc4f66b7c4def1795f`, tree `f673d113fff3e988c7a81800034e3643cb7391b0`. Operator-reported summary SHA-256 `a979c5ee3a6bcc30674c71046ab725d0a2800a7640d1717ab3d120e98ca203d8`. Terminal HOLD in audit of Tools/Conformance/SwiftFixture/Package.resolved: `unexpected local workspace entry`. The report's unsuccessful driver exit is consequential, not a second diagnosed defect. Raw artifacts remain on the host; the operator excerpts have not been independently replayed or authenticated.

| Lock | Before SHA-256 | After SHA-256 | Scope |
|---|---|---|---|
| Root | 4b46c0f9eae64f744903ce62fdb3285370dd6ad118a3243fdff98bb36ed58538 | 1aa9b21dee8e3aa1a0b67aa833149f0011bab4caa1454d0ef556ea0389347a8c | RESOLUTION_ONLY, 27 verified remote checkouts |
| SwiftFixture | f8cac722d0999f1145998ccf7e88c9a3b59cbbc5c92acb9d01e7ce22d612bca8 | 77b7ba2be4682f82026ab63f81a8133bcabdfecc45517de9e194728c8f154fdf | HOLD during audit; pin comparison matched |

Both rows show exactly Crypto, Extras, NIOSSL changes, no additions/removals/unexpected pins. Remaining four packages were not reached.

Native workspace schema 7 local packageRef:
```json
{
  "identity": "rc1-sec04b-source-001",
  "kind": "fileSystem",
  "location": "/workspaces/rc1-sec04b-03824813-run001/rc1-sec04b-source-001",
  "name": "Swift-MCP-SDK"
}
```
Graph agrees on identity, manifest name and exact URL/path. Predecessor incorrectly required the filesystem basename as the workspace name; it already required the manifest name in the graph.

## Narrow change

Require exactly `Swift-MCP-SDK` for workspace packageRef.name, not a union of manifest/basename names. The existing basename-derived identity, exact four-field packageRef inventory, fileSystem kind, exact canonical local path, remote checkout provenance, lock delta, process ownership and disk guards are unchanged. No general schema compatibility claim or new check on the enclosing workspace dependency state. Plan v3 remains byte-identical (`c29e3f5c41ed544bd73ca345db88150f9b4331aa`); all manifests and six baseline locks unchanged. The launcher changes only its bound contract blob.

Local Python 3.13.5 check: exact predecessor helper blob `47941ae7d86a274b45565a4b6b6a68d9acad8a6d` ran 19/19. A path-relocated Run 001 packageRef reproduced the precise RED rejection in the predecessor, then GREEN in the successor. Historical basename-as-name now rejected. Corrected helper `74332c152ddb712ebab2881469b7666e4fbed4c5`, SHA-256 `24785f0ed056b05f048f5f7147ea12c4f24cca4c98eb064e1794aa2f0eeb33aa`: 27/27 controls, including two new witness-shaped positives and six negatives. These are local/synthetic controls, not native SwiftPM execution.

## Run 002

Preserve Run 001 source, evidence, and driver. Use a fresh detached checkout of the exact reviewed successor commit/tree and a new non-existent sibling run directory. Rebind the existing operator wrapper to that successor (commit, tree, branch, launcher blob and fresh paths). Run self-test and read-only preflight first; execute only in an explicitly reserved host window, with the original 10 GiB entry/4 GiB live guards. If insufficient space, HOLD; do not delete Run 001 evidence or silently reduce guards. Re-resolve all six locks; no reuse of historical resolved files or scratch directories as successor proof. Compare repeated root and SwiftFixture receipts, then independently review all six lock pairs, graphs, workspace state and actual checkout audits. A successful run is only RESOLUTION_ONLY_PENDING_REVIEW. No build, merge, risk acceptance or release.
