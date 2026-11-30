# Swift-MCP-SDK

Independent modular Model Context Protocol SDK for Swift — server, client,
STDIO, Streamable HTTP and direct in-process communication.

**Private development scaffold. No SDK library is shipped yet. RC1 HOLD.**

Target: Swift 6.4, macOS 15+, iOS/iPadOS 18+ (applicable products),
Ubuntu ARM64 and x86_64. STDIO is macOS/Linux only. Mobile HTTP servers
are foreground/session-bound, not persistent daemons. All four deployment
profiles are RC1 requirements.

The two original repositories remain the authoritative donors during migration:

- [Swift-MCP-Server](https://github.com/ThorFuchs/Swift-MCP-Server)
- [Swift-MCP-Server-HTTP](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP)

See [architecture decision](Docs/Architecture/ADR-0001-unified-sdk.md),
[planned product inventory](Docs/Architecture/products.json),
[dependency plan](Docs/Architecture/dependency-plan.json),
[donor inventory](Docs/Migration/donor-inventory.json),
[preservation policy](Docs/Migration/PRESERVATION.md),
[release roadmap](Docs/Release/ROADMAP.md) and [scaffold qualification](Docs/Release/U01-SCAFFOLD.md).

U01 contains only a dependency-free internal qualification executable.
No placeholder public library, fabricated resolved graph, donor source import
or release tag. All 19 existing library products and MCPInProcess are planned,
not advertised as available. The repository LICENSE is Apache-2.0 and matches both donor LICENSE blobs.
Original donor NOTICE texts are retained in Docs/Migration/Inventory; final
combined NOTICE and third-party attribution conservation remain release gates.
