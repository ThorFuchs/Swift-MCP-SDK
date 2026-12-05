# H3.1 early diagnostic authorization packet

**Class** `OPERATOR_REQUIRED + REVIEW_REQUIRED + MAINTAINER_DECISION`. **Disposition** `PREPARED_NOT_RUN`. Use this narrow decision only if official H3 linkage blocks scoped M02 progress. No authority to execute is granted by this packet. [Control Tower M02 sequencing review](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/16#pullrequestreview-6203633331)

| Identity | Exact source |
|---|---|
| HTTP H1 base | `2cbedd510b15f510c24373ea45ca4fc9cf754cbe`, tree `fabf6c96283058dad4fc9cae4667d0b73966dba1` |
| H3.1 diagnostic | `ce47a4fabcb381f9d81d73b6855e4ac8393b2131`, tree `226acb782e7954bcdb3d8baf491667a0a9621b45` |
| `Scripts/probe-h3.py` | Git blob `91e1be049a959d37977258833fc4d75e1942d7ce`, SHA-256 `c3d2a3938bf89660eeb237642760bf6923a4fca071ac9af0af481215411d83d3` |
| Official backend under test | `swift-http-server` 0.5.0 at `3e50d9404eb916cd6d030b81af90fdaec73efebc` replacing only `0b8f1691b83a6cedbe1c15096e6b8d7f485d59a9` |
| Retained H1 diagnostic pins | SwiftNIO 2.105.2 at `b003027fc38b649a43e9aad77c3d4e4a2c5b6997`, Core at `d892bd34add1ad067ae6f286bd74c824486d8c07` as recorded by the historical H1 branch pin |

H3.1 isolates two optimized fixture executable links on the H1 graph with the official 0.5.0 tag and Swift Build. It preserves the historical PR #21 failures as evidence. The earlier deprecated-backend result and H1.4 local NIO revert belong to separate diagnostic scopes. H3.1 leaves the mutable Core edge recorded in its historical comparison graph. A passing run establishes a scoped link result only. [Pinned diagnostic contract](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/ce47a4fabcb381f9d81d73b6855e4ac8393b2131/Docs/Release/H3_HTTP_SERVER_REASSESSMENT.md)

## Protected decision, when required

Ask the HTTP owner/maintainer to authorize one native Darwin arm64, macOS 27+ and Apple Swift 6.4.2 slot on the reserved physical host. The operator confirms current processes, Xcode/SDK, storage/device and actual free bytes. The pinned runner checks a fresh build directory and its existing 20 GiB workspace guard. Reserve one serialized native slot with a bounded operator window and a distinct private evidence path. Preserve the workspace and receipt if any step fails or is interrupted. Use only a fresh detached disposable **HTTP** checkout, never an owning donor checkout or shared runner directory. The diagnostic writes a root manifest and two locks in the disposable checkout and lets SwiftPM resolve there. It creates private logs and an archive, with no donor branch writes, workflow dispatch or release action.

After that decision, run only the exact pinned local diagnostic in the disposable checkout and record the actual process exit.

```sh
git rev-parse HEAD 'HEAD^{tree}'
git status --porcelain=v1 --untracked-files=all
python3 -I -B Scripts/probe-h3.py ce47a4fabcb381f9d81d73b6855e4ac8393b2131 /operator-selected/private-evidence-parent
```

Retain both named `SwiftConformanceServer` and `SwiftConformanceClient` Release link receipts, including any exact undefined metadata diagnostics. Cross-check both 29-pin graphs and checkout HEADs after resolution and each link. Supplement the diagnostic's normalized comparisons with checkout tree/clean status, actual root and fixture lock bytes and optional `originHash` handling, exact allowed disposable changes, executable hashes and independent source/candidate identity. Record raw logs, warnings, stage exits, final exit and private archive basename/bytes/SHA-256. A successful command without both named executables and complete integrity receipts is HOLD. A reproduced linker failure stays `LINK_BLOCKED`. Setup/storage failures stay separate. No duplicate retries within this reserved slot by default.

H3 final admission still requires independently reviewed exact official backend/compatible versioned Core graph and the required Debug/Release, root and fixture coverage. H4, H5, platform floors and final shipping consumer admission remain separate. A confirmed need for early H3.1 should be brought with M02 decisions or earlier only at the controlling protected host boundary.
