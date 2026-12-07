# Sprint 2 static catalog and source review

**Status: PARTIAL / REVIEW_REQUIRED.** Exact source: commit `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. This is a catalog-level review, not a complete per-symbol semantic audit or a DocC link check. All comments and symbol links still require real graphs, compiler diagnostics and source review. No finding below is release admission.

## Reconciled findings

### HTTP dependency and shutdown

`Sources/MCPHTTP/MCPHTTP.docc/MCPHTTP.md` describes an earlier one-file local NIO candidate and consumer-local edges as current. At this baseline `Package.swift` requires `https://github.com/apple/swift-nio.git` from 2.105.2; `Package.resolved` pins upstream 2.105.2 at `b003027fc38b649a43e9aad77c3d4e4a2c5b6997`, with Hummingbird 2.29.0 at `aa61ccf3fe6e6c012823a0c08a45d79855a26ee0`. The checkout in the *separate qualification worktree*, inspected read-only, has those matching NIO/Hummingbird revisions and no tracked changes. It is not a dependency checkout of this documentation worktree and does not prove which dependencies a future documentation build uses. No root `.swiftpm` configuration was present at inspection; inspect the actual future build configuration and mirrors independently.

The donor's `Docs/Release/H1_SWIFTNIO_RELEASE_QUALIFICATION.md` identifies the same official NIO 2.105.2 tag as containing upstream PR #3783's early-EOF fix; its release history supersedes the older local candidate context. `Docs/Migration/FirstIntegration/HUMMINGBIRD-RESULTS.md` records the integrated versioned 27-pin graph and Hummingbird migration on its named earlier exact source. Thus the page's present-tense requirement for each consumer to declare a local candidate is stale for the integrated manifest/lock; its historical observations remain tied to their original source, not a blanket claim that all disconnect or shutdown behavior is qualified. `MCPHTTPAuthorization.md` similarly says public NIO packaging remains pending; distinguish official pinning from still-open dependency/security/release admission. Both pages need an evidence-linked update later; neither has been edited here.

At this baseline `Docs/Migration/FirstIntegration/SHUTDOWN-CLOSURE-REVIEW.md` marks SD-F02 partial/review required and SD-F03 HOLD after the retained TLS drain-deadline failure. The qualification branch later advanced; do not assume its disposition applies to this pinned tree. Do not edit `Sources/MCPHTTP/HTTPTransport.swift` under this sprint.

### In-process product status

`Package.swift` declares a public SwiftPM library product and a regular target, but retains the historical target comment "Internal development target; the public product awaits source review." `Docs/Migration/FirstIntegration/IN-PROCESS-PRODUCT-ADMISSION.md` records the maintainer's narrow development-product admission of candidate `d73cd626294dd75467debed874a6641ae783d07f`, with product/registry change `26f7e53c0476be8103b5f90bc6cad62d437f67b7`. `Docs/Release/PRODUCT-READINESS.md` labels it `PUBLIC_DEVELOPMENT` and describes the admitted scope. The historical comment is stale about the current product declaration, but admission is not API freeze, platform/runtime, graph/security, full conformance, main merge or release admission. Source-review and exact-tree review remain distinct; do not infer acceptance of every API from the product's existence. The historical pre-product `NIOTS-INPROCESS-RESULTS.md` is pinned to its earlier state, not a conflicting current decision.

## Catalog review queue

All 17 catalog roots have their matching module landing page; both `<doc:FrozenWireValidation>` and `<doc:ChildProcessOwnership>` point to files present in their own catalogs. File existence does not prove DocC resolution. The 19 Markdown files have no explicit cross-module-qualified symbol links in source; module-specific pages do not provide an integrated SDK navigation root. Symbol resolution, rendered navigation, orphan detection beyond these two explicit article links, assets and code examples require the actual build.

| Catalog or article | Static disposition and evidence to revisit |
|---|---|
| MCPApps | PARTIAL: host rendering/security boundary stated; validate symbol links against `Sources/MCPApps` and implementation. |
| MCPClient | PARTIAL: host-owned transport and schema caveats stated; validate symbols and `Sources/MCPClient`. |
| FrozenWireValidation | PARTIAL: workload is labelled historical; compare cache limits with `Sources/MCPClient` and preserve ADR-0007 evidence scope. |
| MCPClientStdio | PARTIAL: platform/process caveat and ownership stated; validate `Sources/MCPClientStdio` and article link. |
| ChildProcessOwnership | PARTIAL: child teardown and status described; check against `Sources/MCPClientStdio` and lifecycle tests. |
| MCPHTTP | CONTRADICTORY: historical NIO candidate presented as current; shutdown status missing. See reconciliation above. |
| MCPHTTPAuthorization | PARTIAL: host verification is described; stale packaging context above and module-specific "no OAuth client" wording should distinguish `MCPClientAuthorization`. |
| MCPObservability | PARTIAL: redaction and bounds stated; malformed spaces in `at665instruments`, `to1024`, `hard4096ceiling`; validate numbers against source and avoid presenting historical consumer results as current qualification. |
| MCPProtocol | PARTIAL: frozen schema and packaging discussed; its SDK-S01 qualification note is historical and needs exact-subject context. Validate links against `Sources/MCPProtocol`. |
| MCPServer | PARTIAL: host/identity and ownership described; preserve provisional typed-provider/trace status; verify claims against `Sources/MCPServer`. |
| MCPServerTesting | PARTIAL: simulation versus native transport distinction stated; verify against `Sources/MCPServerTesting`. |
| MCPServiceLifecycle | PARTIAL: ownership/cancellation caveats stated; malformed `at most64components`; verify graph and deadline claims in `Sources/MCPServiceLifecycle`. |
| MCPSkills | PARTIAL: publishing and trust boundary stated; validate against `Sources/MCPSkills`. |
| MCPSkillsClient | PARTIAL: verification versus trust distinction stated; validate `Sources/MCPSkillsClient`. |
| MCPStdio | PARTIAL: D28 explicitly marked source-only in the page and test headers; compare `Sources/MCPStdio/StdioTransport.swift`, `FileDescriptorIO.swift` and `Tests/MCPStdioTests/DeferredActivationTests.swift`; do not turn historic baseline results into qualification of these bytes. |
| MCPTasks | PARTIAL: owner, durability and exactly-once caveats stated; verify against `Sources/MCPTasks`; optional notification referee remains unadmitted. |
| MCPTasksClient | PARTIAL: local wait cancellation versus remote cancellation distinguished; verify `Sources/MCPTasksClient`. |
| MCPTasksSQLite | PARTIAL: durability and process ownership described; qualify the historic Core release-qualification reference and check `Sources/MCPTasksSQLite`. |
| MCPTasksTesting | PARTIAL: store contract versus durability explicitly separated; validate `Sources/MCPTasksTesting`. |

None of these PARTIAL classifications asserts that every behavior or API in the page was semantically verified. Product roots for MCPClientAuthorization, MCPHTTPClient and MCPInProcess remain MISSING.

## Examples and source drift

`Examples/` contains five tracked top-level directories: `HTTPServer`, `HTTPShared`, `InProcessClient`, `Shared`, and `StdioServer`. Only HTTPServer, InProcessClient and StdioServer contain their own `Package.swift`; the other two hold shared source files, not standalone packages. No example was compiled for this sprint.

The qualification branch was `9b3d7ef724a4b9c4afbd24ffcc575680f83c00ca` when inspected. Relative to the documentation baseline it changes HTTP event-loop/transport source, two HTTP test files, release/evidence documentation and a verifier (nine paths total). Do not merge or rebase that drift into this sprint. Refresh before later reconciliation.

## Build gate and tool observations

Operator authorized the Mac Studio immediately. A read-only SSH preflight identified arm64 macOS 27.3 build 26C5056a, Xcode 27.2 build 27B52, Swift 6.4.2, DocC SHA-256 `9159abbed3d74f40a12500c02ff7bf856bbf81fb952d86a956f56c9799facd80`, and approximately 21–22 GiB available. The Mac Studio has a 1.4 GiB SwiftPM repository cache but its contents were not yet verified against all 27 lock pins. Concurrent unrelated UI and Swift test processes were observed; another test job was queued. Runner isolation and available build window were not established at this observation. The authorized documentation worktree is on the MacBook, not at the corresponding Studio path. Any staged read-only source snapshot and its isolated scratch path need exact-tree verification and must not reuse mutable qualification outputs. A conservative preliminary planning allowance is at least 8 GiB for independent checkouts/build/graphs plus an 8 GiB free reserve, based on the separate qualification `.build` measuring 3.5 GiB and allowing headroom; this is not a measured upper bound or reservation. Recheck before a build and stop on falling headroom.

On the MacBook, Swift 6.4.2 / Xcode 27.2 build 27B48 and DocC SHA-256 `c0e136d7bcbb8e4631538b96564e9dfc569c23750227fd34619fd469f5a4dbce` were observed; MacBook is not the host authorized for native compilation. `swift package dump-symbol-graph --help` exposes `--minimum-access-level public`, `--skip-inherited-docs` and `--emit-extension-block-symbols`. `swift-symbolgraph-extract -help` exposes per-module `-module-name`, `-I`, `-target`, `-sdk` and output options; the help invocation exited 1 despite printing usage. The precise build/extraction command remains PREPARED_NOT_RUN pending the actual isolated build. DocC supports `--dependency` and `--enable-experimental-external-link-support`; dependency ordering and cross-module results remain unproven.

The two synthetic article-only DocC attempt directories from Sprint 1 were observed still present and were not altered. Native SDK graph/build/DocC runs remain NOT_RUN at this checkpoint.

## Later execution

The operator-authorized graph extraction, DocC proof and browser checks are recorded in [D00-D01-CHECKPOINT.md](D00-D01-CHECKPOINT.md); preflight NOT_RUN observations above are historical. The API semantic review remains incomplete.
