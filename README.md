# Swift MCP SDK

**Swift client and server libraries for the Model Context Protocol (2026-07-28), connecting AI applications to tools and data.**

Swift MCP SDK brings the existing Core and HTTP libraries together in a modular Swift package. The integrated development candidate contains 19 inherited library products and the narrowly admitted `MCPInProcess` development product.

[Developer preview](https://thorfuchs.github.io/Swift-MCP-SDK/) · [Package manifest](Package.swift) · [Product readiness](Docs/Release/PRODUCT-READINESS.md) · [Conformance evidence](Docs/Release/CONFORMANCE-RESULTS.md) · [Licence](LICENSE)

## Development status

This is a public development repository. **No versioned SDK release has been published; RC1 remains HOLD.** Published source and developer documentation do not establish release readiness or a frozen API.

The recorded independent conformance review accepted the 69 required wire-role scenarios on its exact development source and host in Debug and Release. The optional Tasks notification was not scorable upstream, and six optional client-authorization extensions remain unadmitted. See the [conformance record](Docs/Release/CONFORMANCE-RESULTS.md) for precise source identities, warnings and exclusions. Platform, dependency, product and release admission remain separate.

## Explore the SDK

| Capability | Entry points |
| --- | --- |
| Protocol and client/server | `MCPProtocol`, `MCPClient`, `MCPServer` |
| STDIO | `MCPStdio`, `MCPClientStdio` · [server example](Examples/StdioServer/README.md) |
| Streamable HTTP | `MCPHTTP`, `MCPHTTPClient` · [HTTP example](Examples/HTTPServer/README.md) |
| In-process integration | `MCPInProcess` · [consumer example](Examples/InProcessClient/README.md) |
| Extensions and application services | Tasks, Skills, Apps, authorization, lifecycle and observability products; see the [product readiness matrix](Docs/Release/PRODUCT-READINESS.md) |

The development package declares Swift tools 6.4, macOS 15 and iOS 18. Linux and the individual Apple deployment profiles have separate qualification gates; desktop subprocess transport is not an iOS capability. The [package manifest](Package.swift) and [RC1 roadmap](Docs/Release/RC1-BACKWARD-ROADMAP.md) define the actual scope. Do not treat manifest deployment targets as independently qualified minimum-runtime support.

The SDK uses [Swift JSON](https://github.com/ThorFuchs/Swift-JSON) for exact JSON and schema semantics. The integrated library remains a development candidate; the two original donor repositories and their distinct evidence are linked below.

See the [development graph](Docs/Migration/FirstIntegration/DEVELOPMENT-GRAPH.md) and [source-conservation record](Docs/Migration/FirstIntegration/source-conservation.json) for exact donor identities and open qualification gates.

## RC1 release control tower

- [RC1 Backward Roadmap](Docs/Release/RC1-BACKWARD-ROADMAP.md)
- [RC1 Sprint Plan](Docs/Release/RC1-SPRINT-PLAN.md)
- [Codex/agent execution contract](Agents-App.md)
- [Root agent entry point](AGENTS.md)

## Architecture and release governance

The approved target direction is one modular SDK, preserving 19 existing public products and adding the `MCPInProcess` product. The four required RC1 deployment profiles remain mandatory. Read the RC1 backward roadmap and its pinned ADR references before starting implementation.

The two donor repositories remain authoritative until explicit module cutover:

- [Swift-MCP-Server](https://github.com/ThorFuchs/Swift-MCP-Server)
- [Swift-MCP-Server-HTTP](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP)

Codex and other agents must follow [Agents-App.md](Agents-App.md). No merge, tag, release, visibility change, runner/credential change or donor mutation is authorized by this README or the roadmap.

## Historical architecture and qualification inputs

The original U00–U02 scaffold and diagnostic stack is conserved in Git history and in the reviewed [architecture ADRs](Docs/Architecture/ADR-0001-unified-sdk.md), [target inventory](Docs/Architecture/products.json), [donor disposition maps](Docs/Migration/Audit/U00-A-REVERSE-ARCHITECTURE-AUDIT.md), [preservation contract](Docs/Migration/Preservation/U00-B-VERIFIED-PRESERVATION.md), and [platform probe tools](Tools/PlatformFeasibility/README.md).

The [historical U01 scaffold contract](Docs/Release/U01-SCAFFOLD.md), [original roadmap](Docs/Release/ROADMAP.md) and [CI plan](Docs/Release/CI-PLAN.md) describe their pinned historical subjects; they do not replace the current integrated manifest or grant runtime/CI admission. See [integration branch reconciliation](Docs/Migration/FirstIntegration/BRANCH-CONSOLIDATION.md). The Hummingbird-based integration passed a scoped root Debug build and HTTP checks on the recorded source candidate; see the [development receipt](Docs/Migration/FirstIntegration/HUMMINGBIRD-RESULTS.md). The [product readiness matrix](Docs/Release/PRODUCT-READINESS.md) distinguishes imported development code from release admission.

The [in-process consumer](Examples/InProcessClient/README.md) uses the real client and server through the public development products.

## Licence

Original project code is licensed under [Apache-2.0](LICENSE); upstream and donor notices retain their applicable terms.

Maintained by [Thorsten Fuchs](https://github.com/ThorFuchs).
