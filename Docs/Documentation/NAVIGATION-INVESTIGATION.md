# Direct-entry navigation investigation

Status: cause reproduced; production remedy not selected. This investigation used copies of the real four-module static archive, with the `/Swift-MCP-SDK/` project-site prefix; neither the original archive nor a published site was modified. Earlier native build and browser evidence remain in D00-D01-CHECKPOINT.md.

## Observed behavior and mechanism

Direct entry at `/Swift-MCP-SDK/documentation/mcpprotocol/wirecodec/` selects the MCPProtocol navigator even though the merged `index/index.json` has a `Swift MCP SDK` root at `/documentation` and four module children. Its SHA-256 is `b312e39c038527a13fb2525c6670ad1a0654697ed46372048a6e5e10bb9a0bd2`. The shipped renderer `documentation-topic.f9ed709f.js` has SHA-256 `660cbb147dd74f70e145f7c933e5482d0ccceb21730332ec7955b146fdd18c0f`.

The renderer recursively collects the root and children whose type is `module`, extracts `/documentation/<module>` from `window.location.pathname`, and selects the entry whose path ends with that portion. Thus a direct module symbol route selects that module rather than the root. This is renderer behavior, not evidence that the combined index or module archives failed to merge. The index metadata's association with the first archive is not established as the cause.

## Controlled probes

1. In a separate archive copy, adding a root hierarchy reference to the MCPProtocol module and WireCodec render JSON exposed a `Swift MCP SDK` breadcrumb, but direct entry still displayed only the MCPProtocol navigator. The modified `wirecodec.json` SHA-256 was `790cfc278db9d9273c3a7519cf54e197821147b07765e2523ee3cd194927a23d`. This isolates breadcrumb hierarchy from the navigator selection.
2. In another isolated copy, leave render JSON and index unchanged and replace the renderer's single `filter(e=>"module"===e.type)` predicate with a predicate matching no module children. The patched JavaScript SHA-256 was `dd9e155cc49d85632e781130c14d1891057f695ccd59174deb50e2f7ad378f4a`. On the same direct route, the navigator displayed `Swift MCP SDK` and all four modules; searching `StdioTransport` returned MCPStdio results. The search placeholder still said `Search for symbols in MCPProtocol`, so this does not establish a complete or consistent UI fix.

These are diagnostic mutations, not a supported DocC configuration, a production patch or a completed cross-browser test. The browser probes were local; servers were stopped after inspection. Copies were stored under `/private/tmp/swift-mcp-sprint2-continuation/nav-hierarchy/` and `/private/tmp/swift-mcp-sprint2-continuation/nav-renderer/`, respectively, and may be ephemeral.

## Follow-up

Evaluate a supported DocC/renderer option or upstream fix that preserves a global navigator and an accurate search scope on direct entry; test all four modules, search, breadcrumbs, forward/back navigation, and the project-site prefix. If maintaining a renderer customization is proposed, assess version pinning, asset hashes, upgrades and accessibility before a maintainer decision. No deployment or repository visibility change is authorized by this finding.
