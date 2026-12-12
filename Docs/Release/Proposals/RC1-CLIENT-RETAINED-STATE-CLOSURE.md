# Client retained-state closure — D1.2 transfer candidate

Status: PREPARED_NOT_RUN / REVIEW_REQUIRED. RC1 S03-T06 and S09-T01.
Donor [Core PR #65](https://github.com/ThorFuchs/Swift-MCP-Server/pull/65) exact head
fca6a5ff790b3683a7ee23e889286bf0dfb2a6d1, tree 791305759913a235aec493b1995ab52e13d2cc8f.
Donor PR remains draft and its CI/physical HTTP/later-base gates are
open. No donor admission or merge follows from this transfer.

SDK baseline cd5ee57592d39f86972c7037f5c443206e9f256b, tree be92625084763c72ac441f68d45e741771af13f7. The actual SDK Client.swift blob
7953099ee15fcf9999af33894a1359498fd59e75 is byte-identical to the
donor PR's base file. Therefore transfer exactly the reviewed +11/-7
production delta, rather than reimplementing it. Three donor test
files are retained byte-identically on the separate test-only SDK
baseline 803c38620233b6e09b06a8c95e1d9ac8b3d64a75, tree 909b7e8bd7f946333adab7ffdeffdf8e0be9be18. Exact imported blobs:
- Sources/MCPClient/Client.swift 31950a0ea36047bc9165bd300219076bd418d757
- Tests/MCPClientTests/ClientCatalogIdentityBoundaryTests.swift 5bafda58b192bf1be0b444503807e58c4b8675aa
- Tests/MCPClientTests/ClientRetainedStateTests.swift 563b031ca29605edbec6dda856eed9a2e5b172ca
- Tests/MCPClientWireCacheTests/ClientDynamicSchemaRetentionTests.swift ee65e96b368b5d9e911297b6d4f85e42070fb10e

The donor's existing reported 942 cumulative native executions remain
historical evidence for its exact donor identities. Combined SDK
native build/runtime NOT_RUN. Execute baseline and correction, then
the full catalog, retained-state, wire-cache, MRTR/subscription and
physical HTTP consumer witnesses on exact SDK. No public API,
manifest, lock, reference or existing test change; no protected action.

D2 aggregate retained catalog count/byte bound, D3 aggregate dynamic
schema cache bound, D4 resource/extension identity policy, D5
authorization-context lifetime and D6 combined qualification are
not closed by D1.2. The older roadmap explicitly retains all of them.
Existing per-operation limits, 256-entry dynamic plan cap and local
catalog generation logic do not establish an aggregate byte bound.
Review the original [donor findings](https://github.com/ThorFuchs/Swift-MCP-Server/blob/fca6a5ff790b3683a7ee23e889286bf0dfb2a6d1/Docs/Release/CORE_29_A22D_RETAINED_STATE.md)
and define exact bounded contracts before claiming source freeze.
Do not auto-retry tools or silently discard known schemas in a way
that weakens validation. No new public API or numerical cap assumed.
