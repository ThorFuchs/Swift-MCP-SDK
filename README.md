# Swift-MCP-SDK

Private unified Swift Model Context Protocol SDK program. This branch is an integrated development candidate containing the 19 inherited Core and HTTP library products. **No SDK release is shipped and RC1 remains HOLD.** The planned production `MCPInProcess` product is not yet implemented.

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
