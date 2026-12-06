# Swift-MCP-SDK

Private unified Swift Model Context Protocol SDK program. This branch is an integrated development candidate containing the 19 inherited Core and HTTP library products. **No SDK release is shipped and RC1 remains HOLD.** An internal `MCPInProcess` session candidate exists; its public product awaits narrow maintainer admission following the ownership corrections.

See the [development graph](Docs/Migration/FirstIntegration/DEVELOPMENT-GRAPH.md) and [source-conservation record](Docs/Migration/FirstIntegration/source-conservation.json) for exact donor identities and open qualification gates.

## RC1 release control tower

- [RC1 Backward Roadmap](Docs/Release/RC1-BACKWARD-ROADMAP.md)
- [RC1 Sprint Plan](Docs/Release/RC1-SPRINT-PLAN.md)
- [Codex/agent execution contract](Agents-App.md)
- [Root agent entry point](AGENTS.md)

## Architecture and release governance

The approved target direction is one modular SDK, preserving 19 existing public products and adding the planned production `MCPInProcess` product. The four required RC1 deployment profiles remain mandatory. Read the RC1 backward roadmap and its pinned ADR references before starting implementation.

The two donor repositories remain authoritative until explicit module cutover:

- [Swift-MCP-Server](https://github.com/ThorFuchs/Swift-MCP-Server)
- [Swift-MCP-Server-HTTP](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP)

Codex and other agents must follow [Agents-App.md](Agents-App.md). No merge, tag, release, visibility change, runner/credential change or donor mutation is authorized by this README or the roadmap.

## Historical architecture and qualification inputs

The original U00–U02 scaffold and diagnostic stack is conserved in Git history and in the reviewed [architecture ADRs](Docs/Architecture/ADR-0001-unified-sdk.md), [target inventory](Docs/Architecture/products.json), [donor disposition maps](Docs/Migration/Audit/U00-A-REVERSE-ARCHITECTURE-AUDIT.md), [preservation contract](Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md), and [platform probe tools](Tools/PlatformFeasibility/README.md).

The [historical U01 scaffold contract](Docs/Release/U01-SCAFFOLD.md), [original roadmap](Docs/Release/ROADMAP.md) and [CI plan](Docs/Release/CI-PLAN.md) describe their pinned historical subjects; they do not replace the current integrated manifest or grant runtime/CI admission. See [integration branch reconciliation](Docs/Migration/FirstIntegration/BRANCH-CONSOLIDATION.md). The Hummingbird-based integration passed a scoped root Debug build and HTTP checks on the recorded source candidate; see the [development receipt](Docs/Migration/FirstIntegration/HUMMINGBIRD-RESULTS.md). The [product readiness matrix](Docs/Release/PRODUCT-READINESS.md) distinguishes imported development code from release admission.

The [prepared in-process consumer](Examples/InProcessClient/README.md) uses the real client and server; it can be built after the `MCPInProcess` product is admitted.
