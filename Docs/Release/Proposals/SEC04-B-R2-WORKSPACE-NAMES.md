# SEC04-B-R2 — bounded local workspace name alternatives

**SOURCE_RECOVERY / RUN_003_NOT_RUN / SECURITY_HOLD / RC1_HOLD**

## Comparative native witness

Run 002 source `6c297a5d7fdbc0184bb3896e048bb225440a51fe`, tree `1ec0af6f063c1ce7b0eacaffa3d197fcdd9ee236`. Operator-reported summary SHA-256 `9879c3c2a0fee64c6f1b10e90f7998c8a1a086f7fd10348df72a9a894d8383e8`. HOLD in HTTPServer audit: unexpected local workspace entry. All five consumer manifests at this source explicitly declare name Swift-MCP-SDK and a relative local SDK path.

SwiftPM 6.4.2 workspace schema 7 produced these two representations in the same execution. Both packageRef records have exactly identity, kind, location, name. Identity rc1-sec04b-source-002, kind fileSystem, location /workspaces/rc1-sec04b-6c297a5d-run002/rc1-sec04b-source-002; SwiftFixture name Swift-MCP-SDK; HTTPServer name rc1-sec04b-source-002. Both enclosing rows report basedOn null, state.name fileSystem, state.path matching location, subpath matching basename. Both graph nodes report name Swift-MCP-SDK, same identity, same url/path, version unspecified and default trait. These are operator-reported excerpts, not independently authenticated raw evidence.

| Package | Before SHA-256 | After SHA-256 | Scope |
|---|---|---|---|
| Root | 4b46c0f9eae64f744903ce62fdb3285370dd6ad118a3243fdff98bb36ed58538 | 1aa9b21dee8e3aa1a0b67aa833149f0011bab4caa1454d0ef556ea0389347a8c | RESOLUTION_ONLY; 27 remote checkouts |
| SwiftFixture | f8cac722d0999f1145998ccf7e88c9a3b59cbbc5c92acb9d01e7ce22d612bca8 | 77b7ba2be4682f82026ab63f81a8133bcabdfecc45517de9e194728c8f154fdf | RESOLUTION_ONLY; 27 remote checkouts |
| HTTPServer | 487ef4d73f38021da9669e55d0cd4a90f44367f2dc79200796d2319615900130 | 0b349ffe0b0fc8183ece8a89faa83fcd0d87edeb4fae733f156626ac6ad63bc9 | HOLD during audit; exact pin comparison matched |

All three pin comparisons show exactly Crypto, Extras, NIOSSL changes, no additions/removals/unexpected pins. Root and SwiftFixture before/after hashes repeat Run 001 operator excerpts exactly. Remaining three packages not reached. No extrapolation of audit PASS to HTTPServer or successor. Host free space observed 11.75 GiB.

## Narrow change and qualification

Only the workspace name predicate changes from exact manifest name to the closed pair (manifest name, exact current checkout basename). The graph still requires the manifest name. No arbitrary name acceptance, no normalization of name spelling, no location aliases, no change to identity, fileSystem kind, exact field inventory, canonical path, remote checkout audit, lock deltas or host guards. No new claim about enclosing workspace-state verification or general schema compatibility. Both observed variants are valid at the level of this local reference predicate, not independent proof of package provenance. Plan v3 remains byte-identical; manifests and baseline locks unchanged. Launcher rebinds only CONTRACT_BLOB.

Exact R1 helper 74332c152ddb712ebab2881469b7666e4fbed4c5 re-executed: 27/27. Relocated HTTPServer witness reproduces R1 RED; both observed name forms GREEN under R2. R2 helper 4e01c1708c0fe9e72be6a7bc66f1456857114275 (SHA-256 8c5bd6262490b8421195c8db2afa88b927e799b21d0d9b6b42f0012afb290275) ran 43/43 in Python 3.13.5. Sixteen additional controls, including mixed-case basename positive, both Run 002 witness positives, graph and negative controls for wrong names, identity, kind, path, field inventory. Prior basename rejection changed to positive, not silently deleted. Local/synthetic checks only; native successor resolution NOT_RUN.

## Run 003 and custody

Preserve prior source and all raw artifacts; no automatic deletion, cache reuse, lock reuse, or retry. At 11.75 GiB free, the existing 10 GiB entry guard alone is not proof of capacity for a full six-package replay. Measure actual occupied storage first; prefer a separate adequately provisioned Ubuntu 24.04 x86_64 / Swift 6.4.2 host if necessary. Do not lower 10 GiB entry / 4 GiB live guards. Fresh exact successor detached checkout and non-existent evidence path, separate host-window confirmation. All six packages must resolve and audit on successor; compare first three lock hashes against operator witnesses. A complete run remains RESOLUTION_ONLY_PENDING_REVIEW until independent review. No build, merge, risk acceptance or release.
