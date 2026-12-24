<!-- swift-banner:start -->
<h1 align="center" id="swift-mcp-sdk">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Identity/compact/dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="Docs/Identity/compact/light.svg">
    <img alt="Swift MCP SDK" src="Docs/Identity/compact/light.png" width="100%">
  </picture>
</h1>
<!-- swift-banner:end -->

[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://www.swift.org)
[![License: Apache-2.0](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)

> [!IMPORTANT]
> **This repository is archived and no longer maintained.** It never had a release. We now work on and with the official
> [Swift MCP SDK](https://github.com/modelcontextprotocol/swift-sdk). Use that for new projects.

| Looking for | Go to |
|---|---|
| MCP clients and servers in Swift | [modelcontextprotocol/swift-sdk](https://github.com/modelcontextprotocol/swift-sdk), the official SDK |
| Task store, HTTP endpoint, Hummingbird, schema validation and other add-ons | [Swift-MCP-Extensions](https://github.com/ThorFuchs/Swift-MCP-Extensions) |
| MCP servers mounted as a filesystem | [Swift-MCPFS](https://github.com/ThorFuchs/Swift-MCPFS), which started here under `Experimental/` |

The code stays readable. Work that was never merged is on the branches of the closed pull requests, most of it in
[#22](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/22). Everything below describes the project as it was in December 2026.

## Project record

Unified Swift Model Context Protocol SDK program. This branch is an integrated development candidate containing the 19 inherited Core and HTTP library products and the narrowly admitted `MCPInProcess` development library. **No SDK release is shipped and RC1 remains HOLD.**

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
