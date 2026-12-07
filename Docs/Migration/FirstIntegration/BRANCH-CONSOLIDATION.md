# Integration branch reconciliation — U00–U02 historical stack

Status: DEVELOPMENT CONSOLIDATION ONLY. No M01–M06, donor cutover, native/platform, dependency or release admission. Maintainer requested stepwise consolidation of SDK remote branches on 2026-12-06.

## Exact parents

- Integrated SDK PR #20: `87c2b4ba6bb58f1abd10ff3eb5e802341ca3a3dc`, tree `22dd99542e67de7f010d6fca7d26b0eb8c020cc2`.
- Original stacked PRs #2–#8: tip `fd6b52b6fe1920a2fd1860e69471e5682a072e62` (U02.1), common original base `41ad5f2284b0490edad862dcc907bc588d490865`. Preserve the original stack as a real merge parent, not a squash or history rewrite.

## Path-level resolution

The complete original-stack delta has 49 paths: 18 already identical in the integration candidate; 28 absent, now conserved verbatim by Git blob and mode; 3 divergent root paths explicitly resolved. No old-stack deletion is pending.

- `Package.swift`: retain the integrated 19-product manifest unchanged, not the historical scaffold manifest. The historical scaffold executable remains a retained tool/source; its original qualification applies only to its original exact tree.
- `README.md`: keep the current integrated-development and RC1 HOLD description, add links to the retained historical inputs and the known root-build blocker.
- `.gitignore`: preserve original ignore patterns and the scaffold additions; additionally ignore the known private T02 workspace naming pattern at repo root. No private evidence imported.

### Already byte-identical (18 paths)
- `Docs/Architecture/ADR-0001-unified-sdk.md`
- `Docs/Architecture/ADR-0002-application-integration-and-developer-experience.md`
- `Docs/Architecture/ADR-0003-consumer-api-strategy.md`
- `Docs/Architecture/ADR-0004-platform-portability.md`
- `Docs/Architecture/dependency-plan.json`
- `Docs/Architecture/products.json`
- `Docs/Migration/Audit/U00-A-REVERSE-ARCHITECTURE-AUDIT.md`
- `Docs/Migration/Audit/branch-deltas.json`
- `Docs/Migration/Audit/core-path-disposition.json`
- `Docs/Migration/Audit/http-path-disposition.json`
- `Docs/Migration/Audit/target-map.json`
- `Docs/Migration/Inventory/LICENSE-RECEIPT.md`
- `Docs/Migration/Inventory/core-NOTICE.txt`
- `Docs/Migration/Inventory/core-tree.json`
- `Docs/Migration/Inventory/http-NOTICE.txt`
- `Docs/Migration/Inventory/http-tree.json`
- `Docs/Migration/PRESERVATION.md`
- `Docs/Migration/donor-inventory.json`

### Restored exactly from original stack tip (28 paths)
- `Docs/Migration/Audit/ApplicationIntegration/DECISION-RECEIPT.md` · `6a7501efc50e57604262d46a9b825f8aa3069083`
- `Docs/Migration/Audit/ApplicationIntegration/Historical/ApplicationIntegrationRoadmap.md` · `f0e901a439a85450ce6fc2c934eccabf5f675af7`
- `Docs/Migration/Audit/ApplicationIntegration/Historical/CS3-ClientAPIReview.md` · `057aec8ec16fe811ade8c542aa9a58a84a359764`
- `Docs/Migration/Audit/ApplicationIntegration/Historical/ServerAPIDesign.md` · `f375ac1e76334516ce22c2eaec63f51d7123df1b`
- `Docs/Migration/Audit/ApplicationIntegration/U00-C-APPLICATION-DEVELOPER-EXPERIENCE.md` · `3f6b398bc3ea08a8e9948b991f50a8698633a0c6`
- `Docs/Migration/Audit/ApplicationIntegration/developer-kit-plan.json` · `5174a25b068a885c64a15d9a4b532273fa1aa17a`
- `Docs/Migration/Audit/ApplicationIntegration/integration-map.json` · `f41b53ae1002eddebbfdbc652535989715a202d3`
- `Docs/Migration/Audit/ApplicationIntegration/source-register.json` · `95038b2fa8ed07257a0c561942fff3269450b77d`
- `Docs/Migration/Audit/ConsumerAPI/U00-D-CONSUMER-API-STRATEGY.md` · `1815598ce92896cd7bab274ac1e3f0ac1f24abd2`
- `Docs/Migration/Audit/ConsumerAPI/consumer-journeys.json` · `859bd7d52ad935936e17a2f210f86f6d9d0a6408`
- `Docs/Migration/Audit/ConsumerAPI/consumer-product-map.json` · `def7e5fb1a6bc84d8576b6ce278d4e80ddc36ffb`
- `Docs/Migration/Audit/PlatformPortability/U00-E-PLATFORM-PORTABILITY.md` · `1f2f0c607fb452fca3e9de9a8a59000084571ba0`
- `Docs/Migration/Audit/PlatformPortability/platform-admission.json` · `2b05622c5bc6faa4765ea9301c18453b9025f7cc`
- `Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md` · `493d640e8e081528a80e5f3686b0cb74983834d2`
- `Docs/Release/CI-PLAN.md` · `1d0a2ea83670c993e8c1be0847482b085c972b42`
- `Docs/Release/ROADMAP.md` · `86a04cfa01b4817134cd6f7f1dab5f3ff10cca2f`
- `Docs/Release/U01-SCAFFOLD.md` · `a81560a9ae18011d7c29b74e7e2baa41d9e65994`
- `Docs/Release/U02.1-PLATFORM-FEASIBILITY.md` · `dc4509330de10e3eb6b5da80d78f8ca461629dc1`
- `Scripts/preserve-donors.py` · `19fa6d6cd08531761423a4d048165f2d6458ddf8`
- `Tools/PlatformFeasibility/Probes/FloorProbe.swift` · `6babb207aad8b3f3c3fd4fcc6baccd92ce644aac`
- `Tools/PlatformFeasibility/Probes/GraphProbe.swift` · `e0882555bd6f79f8991a6e9cd55da14d011e5211`
- `Tools/PlatformFeasibility/Probes/WasmProbe.swift` · `09625dcedf08c41c8bc873ebe84aa48a8431d4b2`
- `Tools/PlatformFeasibility/Probes/WireWitnesses.swift` · `fad9d3f1d27cfcd56311588b8227592cad091557`
- `Tools/PlatformFeasibility/README.md` · `c4456b28340ed6aae2318df75ac0e7c56adb08f5`
- `Tools/PlatformFeasibility/plan.json` · `290afbca3a2b0baa442d716867ae284c59035635`
- `Tools/PlatformFeasibility/run-node.mjs` · `5ec3e3bf4d5a8774dd608fe496fc7f79af395902`
- `Tools/PlatformFeasibility/run.py` · `e171f4d4dce1eaa073b32fa8b3956076c2f2afae`
- `Tools/ScaffoldCheck/main.swift` · `47b05ab0fbcb4f716754580abe55f9168bb1c9e4`

The historical planning docs, receipts, and tools are retained as historical inputs, not executed or marked accepted by this merge. This change must preserve the exact integrated Sources, Tests, Contracts, Reference, Package.swift and Package.resolved identities. No new runtime target, workflow, dependency or platform-floor change. Original donor repositories remain authoritative pending explicit cutover. PR #20 is still a development draft. Full root build/test remain HOLD on the macOS 15 HTTP server availability conflict; MCPInProcess remains unimplemented.
