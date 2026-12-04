# Swift-MCP-SDK

Private unified Swift Model Context Protocol SDK program. The repository is a development scaffold; **no SDK library is shipped and RC1 remains HOLD**.

## HCI1 backend control tower

- [HCI1 Backend Roadmap](Docs/Release/HCI1-BACKEND-ROADMAP.md)
- [HCI1 Backend Sprint Plan](Docs/Release/HCI1-SPRINT-PLAN.md)
- [Codex/agent execution contract](Agents-App.md)
- [Root agent entry point](AGENTS.md)

## Architecture and release governance

The approved target direction is one modular SDK, preserving 19 existing public products and adding the planned production `MCPInProcess` product. The four required RC1 deployment profiles remain mandatory. Read the HCI1 roadmap and its pinned ADR references before starting implementation.

The two donor repositories remain authoritative until explicit module cutover:

- [Swift-MCP-Server](https://github.com/ThorFuchs/Swift-MCP-Server)
- [Swift-MCP-Server-HTTP](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP)

Codex and other agents must follow [Agents-App.md](Agents-App.md). No merge, tag, release, visibility change, runner/credential change or donor mutation is authorized by this README or the roadmap.
