# U00-A — Reverse architecture and transplantation audit

**Disposition: STATIC_MAPPING_COMPLETE / REVIEW_REQUIRED.**  
**Transplantation, native qualification, preservation and RC1 remain HOLD.**

Date: 2026-11-30. Audit target scaffold [f662faf1123825da700bd872239db6b8e072747a](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/f662faf1123825da700bd872239db6b8e072747a/Docs/Architecture/products.json).
Donor main snapshots: Core [1b44c3c91d9f1ce128401e3ba2679555c11ab700](https://github.com/ThorFuchs/Swift-MCP-Server/commit/1b44c3c91d9f1ce128401e3ba2679555c11ab700),
HTTP [2cbedd510b15f510c24373ea45ca4fc9cf754cbe](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/commit/2cbedd510b15f510c24373ea45ca4fc9cf754cbe). These are not final donor freezes.

This is a backwards audit from the 20 planned public products and four deployment
profiles. It inventories every root source/test target, manifest-declared internal
and external product dependency, root snapshot path and relevant active
development delta. It uses exact remote tree metadata, manifests and targeted
contract source reads, not exhaustive line-by-line review, independent rehash
of all source bytes, actual SwiftPM evaluation, or a native run. Historical
qualification statements are linked donor receipts, not newly executed tests.

## 1. Conservation and target coverage

| Population | Core | HTTP | Total |
| --- | ---: | ---: | ---: |
| Public library products | 15 | 4 | 19 |
| Source targets | 17 | 4 | 21 |
| Root test targets | 16 | 4 | 20 |
| Sources blobs | 120 | 25 | 145 |
| Swift source files | 101 | 23 | 124 |
| Tests blobs | 88 | 18 | 106 |
| Swift test files | 74 | 14 | 88 |
| Frozen Reference files | 194 | 0 | 194 |
| Tools | 4 | 20 | 24 |
| Examples | 122 | 5 | 127 |
| Other root/doc/script/CI files | 64 | 27 | 91 |
| Total Git blob entries | 592 | 95 | 687 |

Counts include Git symlinks as entries, not dereferenced files; root test target
counts exclude nested fixture/example targets. 687/687 blob entries now have
a proposed disposition; 472 have unique proposed target paths, 215 require
historical custody, policy reconciliation or a later destination decision.
Null target never means delete. No source file has been transplanted by this audit.
All 948 recursive tree metadata entries (including directory entries) match
the scaffold snapshots. 194/194 reference-manifest paths match Git blob and
byte-count metadata; no unlisted Reference path. Full independent SHA-256
rehashing is a later preservation gate.

Machine-readable authority for this audit:
- [target-map.json](target-map.json): all 21 source and 20 root test targets,
  literal manifest declarations, internal edges, external products with
  declared conditions, counts, test dependencies and two private targets.
- [core-path-disposition.json](core-path-disposition.json) and
  [http-path-disposition.json](http-path-disposition.json): every original
  path/blob/mode/size and proposed disposition, including non-source files.
- [branch-deltas.json](branch-deltas.json): immutable overlay heads, GitHub
  comparison scope, changed path inventory, source authority and evidence.
  A diverged comparison is relative to its merge base, not a fresh
  combined-tree diff or evidence that it is safe to merge.

All source and test target names are disjoint across donors. Static root
target edges after replacing external Core product references with local
target edges are acyclic. This does not prove SwiftPM dependency resolution,
availability, package identity or external consumer feasibility.

## 2. Target ownership and precise import waves

Use unchanged module and directory names for byte-identical initial imports;
do not rename public symbols or refactor during conservation. Two internal
targets are **not** public products. Source DocC and embedded resources
travel with their targets. Source owner remains the donor until cutover.

| Wave | Target(s) | Canonical owner / purpose | Admission notes |
| --- | --- | --- | --- |
| U03.1 | MCPProtocol | Core; exact wire, frozen schema, IDs, text, codec | Frozen resources and reference manifest; authority decision below |
| U03.1 | MCPSkillsFormat (internal) | Core; shared frontmatter projection | Not an independent general YAML library; preserve both consumers |
| U03.2 | MCPJSONSchemaAdapter (internal) | Core; compiler, validator, header declarations, budget bridge | Preserve generation/validation and limits; no parallel schema engine |
| U03.3 | MCPServer | Core; dispatcher, catalog, provider, budgets, lifecycle, MRTR/events | Preserve admission, principal, terminal owner, subscriptions |
| U03.3 | MCPClient | Core; typed request engine, transport seam, catalog/wire cache | A2.2c/d and A2.3 remain active; do not import unadmitted deltas |
| U03.4 | MCPServerTesting | Core; bounded harness, loopback, clocks, events | Public testing product; keep existing API, not a production dependency |
| U03.4 | MCPStdio, MCPClientStdio | Core; real FDs and child process | Desktop only; B3 combined audit pending, fixture/test ownership |
| U03.4 | MCPServiceLifecycle, MCPObservability | Core; host-owned service drain and instrumentation | Distinguish global server ownership from per-origin mobile/embedded transport |
| U03.4 | MCPTasks, MCPTasksClient | Core; task runtime/store contract and typed client | A2.3 task client deltas pending reconciliation |
| U03.4 | MCPSkills, MCPSkillsClient | Core; catalog/server and client verification | A2.3 skills deltas pending, shared internal parser |
| U03.4 | MCPApps | Core; MCP Apps extension | No new UI dependency or mobile runtime claim |
| U03.5 | MCPTasksSQLite, MCPTasksTesting | Core; durable store, reusable conformance kit | Preserve SQLite reopen/schema/corruption tests and independent SQLite conformance |
| U04.1 | MCPHTTP | HTTP; admission/authority, read/write, SSE and real listener | H3/H4 and macOS15/iOS18 disconnect handling open |
| U04.1 | MCPHTTPClient | HTTP; real HTTP exchange/SSE parser and authorization interface | A2.2b.5 and typed Core consumer compatibility |
| U04.2 | MCPHTTPAuthorization | HTTP; protected resource verification and scope policy | Keep verifier injected; no reverse dependency into Core |
| U04.2 | MCPClientAuthorization | HTTP; OAuth/discovery/PKCE/credential storage | Preserve host user agent and token store seams; security audits open |
| U05 | MCPInProcess (new product) | Unified; host-trusted direct transport | Existing test loopback seed; new explicit production contract and tests |

The topological layers in target-map.json are dependency order, not an
authorization to import. U03 can be split into separately admitted atomic
changes; tests with cross-module/fixture dependencies are carried forward and
executed once their complete closure exists. Keep testing products visible
as existing public products; do not introduce production dependencies on them.
Expected target library count after adding MCPInProcess: 20 public products,
22 library source targets (including two internal). Additional test targets
and tools are not part of that library count.

## 3. Functional overlap and decisions

### OA-01 — Header declaration and value semantics (shared oracle; no refactor during import)

Source witnesses:
- [MCPClient/ToolHeaders.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPClient/ToolHeaders.swift)
  (9fafa04f...): synchronous raw-schema walk and HeaderValue.encode; used by
  Client only when transport.mirrorsToolParameters is true.
- [MCPProtocol/HeaderDeclaration.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPProtocol/HeaderDeclaration.swift)
  (2929392f...): scalar-exact path model.
- [MCPJSONSchemaAdapter/HeaderDeclarations.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPJSONSchemaAdapter/HeaderDeclarations.swift)
  (b5c6bb43...): bounded traversal of recognized schema positions, charge/inspect
  seams, declaration limits, ASCII case folding.
- [MCPHTTP/ToolHeaderMapping.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPHTTP/ToolHeaderMapping.swift)
  (787e04e9...): budgeted validation against body and received headers.
- [MCPHTTP/StandardHeaders.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPHTTP/StandardHeaders.swift)
  (1360b7ae...): bounded HeaderMirror encode/decode, canonical base64 and
  header multiplicity checks.

There is real overlap in annotation scanning, token and sentinel handling.
Client and server currently enforce different traversal and size policies.
Do not replace either with the other without tests. The proper target is a
shared specification/oracle and bounded reusable primitives with explicit
role-specific policies, not transport coupling or a new public header product.
Test cross-role Unicode scalar identity, annotation reachability (known schema
positions vs unknown metadata), duplicate names, canonical base64, byte limits,
null/absent, exact integers and conversion extremes. A source hypothesis
worthy of an isolated test is Client ToolHeaders.headers using abs(Int64) on
the converted value; test Int64.min without allowing a trap, not a claim of a
native failure or an instruction to fix outside its owner. Coordinate with
A2.2d and do not silently alter public ToolHeaders/HeaderValue API or weaken
server resource budgets. Preserve both implementations initially.

### OA-02 — Protocol, dispatch and authentication are complementary

[Core architecture](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Docs/ARCHITECTURE.md) and
[VerifiedPrincipal](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/VerifiedPrincipal.swift)
place trusted identity in MCPServer. HTTP AuthorizationMiddleware verifies
bearer credentials and produces that principal; HTTPClientAuthorizing is
an injected client seam implemented by OAuthClient. These are distinct
responsibilities, not duplicate auth engines. Keep Core transport-neutral,
keep authorization policy separate from HTTP routing, and avoid an
MCPHTTP <-> MCPHTTPAuthorization or MCPHTTPClient <-> MCPClientAuthorization
dependency cycle. Host owns verifier, credential persistence, consent and
application lifecycle. Final security tests include H5 redirects, reserved
headers, restore/refresh/sign-out races and peer authorization.

### OA-03 — Shared ownership contracts, separate physical transport implementations

[ClientTransport](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPClient/ClientTransport.swift)
requires ordered awaited callback, backpressure, terminal completion or
throw, and cancellation. STDIO frames and subprocess lifecycle, HTTP
request/SSE processing and server NIO writes are not interchangeable.
Server event ownership and per-transport physical writes must remain distinct.
Do not merge BoundedWriter, HTTPResponseWriter and SSEWriter simply because
all handle output. Share test contracts for cancellation, receiver failure,
terminal attempts, bounded queues, physical cleanup/join and recovery; preserve
native socket/FD tests. H4 head/static write gap and A2.2b.5 HTTP client
counterpart are independent release gates.

### OA-04 — In-process is an additive production transport, not an alias

Existing [LoopbackTransport](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServerTesting/LoopbackTransport.swift)
is 21 lines, calls Server.dispatchEvents with .http mode, takes an explicit
VerifiedPrincipal and uses the default false mirrorsToolParameters; it
does not send HTTP headers or network bytes. [Server.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/Server.swift)
has admitted-ingress dispatch with a diagnostic transport seam.
[EventChannel.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/EventChannel.swift)
currently declares DeliveryMode stdio/http; no distinct production in-process
delivery mode is established by this audit. Preserve test product behavior.
Production MCPInProcess should depend only on MCPClient/MCPServer/MCPProtocol
and necessary explicit external products, not MCPServerTesting. Decide whether
reuse via an existing admitted-ingress seam suffices; test trust, per-origin
identity, event/terminal order, cancellation/join, reentrant calls, bounds and
recovery. Do not assume direct loopback is HTTP conformance. Actual HTTP
loopback must independently run real HTTP client/server over TCP, with JSON
and SSE, explicit host trust and no unconditional assumption of localhost
authentication.

### OA-05 — Service lifecycle vs app lifecycle

[ServerService](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServiceLifecycle/ServerService.swift)
owns dependency-ordered children, is one-shot, and has an initializer which
globally stops Server admission and closes subscriptions; its closure
initializer explicitly supports a shared core with connection-specific stop.
Keep service orchestration for desktop daemons. Mobile/Profile C/D requires
app-owned start/stop/join, per-origin cleanup and recovery, not global stop of
a shared core. Do not assume a shut-down one-shot service restarts; use fresh
transport/session when needed and verify exact lifecycle. Existing scaffold
desktop-only label for service hosting is intentional conservative scope;
portable subsets may be evaluated separately, not claimed today.

## 4. Missing or divergent infrastructure

### OA-06 — One reference authority, unresolved normative conflict

Core is the canonical origin of all 194 frozen reference files plus
Contracts/reference-manifest.json. MCPProtocol/Resources/schema.json and
Reference/Protocol/schema/2026-07-28/schema.json are the same blob
213c58f6d9a1c2ce6ad055afe90bbdb095a29ee8 (181474 bytes).
Retain both paths: one is a bundled resource, one a provenance artifact.
Frozen [schema.ts](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Reference/Protocol/schema/2026-07-28/schema.ts)
(9b55feeb...) defines JSONValue as string | number | boolean | null | object |
array. Frozen [schema.json](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Reference/Protocol/schema/2026-07-28/schema.json)
has recursively array/object and scalar string/integer/boolean only.
This is a directly observed authority mismatch, not a decision that null or
fractional numbers are normatively invalid. Core A2.2c.2d R2 separately
characterizes generated-schema admission; release decision and impact audit
across JSONObject consumers remain open. Never silently replace frozen bytes,
regenerate a different schema, or bypass validation to get green.

### OA-07 — Qualification infrastructure must be conserved, not overwritten

Root test targets: 16 Core and four HTTP; exact direct dependency lists in
target-map.json. MCPClientTests currently depends on MCPClientStdio;
MCPHTTPTests depends on MCPServiceLifecycle and real NIO. Separate portable
and desktop-only test closures without dropping any tests, assertion or fixture.
MCPTasksTesting is a public conformance kit exercised by store tests, including
MCPTasksSQLiteTests; no missing standalone root test target implied.
MCPSkillsFormat is internal with coverage through its consumers; maintain
cross-role cases. Preserve 88 Swift test files and all resources/exclusions.

Core [StdioFixture](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Tools/StdioFixture/Package.swift) plus
StdioServer example executable are built by Core Scripts/test.sh with
MCP_STRICT_RESOLUTION and MCP_FIXTURE_CONFIGURATION; retain correct matching
Debug/Release fixture and real subprocess tests. HTTP
[SwiftFixture](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Tools/Conformance/SwiftFixture/Package.swift)
has shared ConformanceFixture, both executable fixtures, FixtureTests and
pinned Node/npm referee. Its old remote Core plus local HTTP dependency must
become a single local unified package identity for internal testing, and a
separate fresh external consumer must use a real version requirement. Re-resolve
all nested locks; no stale donor package identity or path. Preserve separate
official server and client referee lanes, exact frozen 37 server / 32 client
required sets, classified supplements, raw exits/wire/joins and historical
warning/skips (not successes). H5.2/H5.3 already implement stricter gates on
their unmerged branch; prefer reviewing them over another independent rewrite.
HTTP Tools/Conformance/README currently says client out of scope and Tasks
unsupported; stale relative to native H1/CT01 evidence, reconcile, do not
promote old counts. Actual Tasks notification delivery remains an open proof.
H5.4 external TLS/OAuth consumer source is prepared but not natively proven.
No UI app or Node tooling is added to the shipping library dependency graph.

Core has 15 public DocC catalogs; HTTP main two. Two missing catalogs
(MCPHTTPClient, MCPClientAuthorization) already prepared on H5 at 9c87f45.
New MCPInProcess requires one additional catalog; target 20. Core/H5
Scripts/build-docs.sh have same pattern, different product lists; unify
after preservation, warnings-as-errors and exact symbol inventory. Not
evidence of actual combined DocC success.

### OA-08 — Exact path collisions and example split

14 common paths across donors; four same blob (.editorconfig, CONTRIBUTING.md,
LICENSE, SECURITY.md), ten distinct. All are root/policy/script/doc/example
paths; no Sources or Tests collisions. Keep both original origins, deduplicate
only identical bytes after checking links. Conflicts:
.github/workflows/ci.yml, .gitignore, AGENTS.md, Docs/ADR/0001-lean-process.md,
Examples/Shared/ExampleCatalog.swift, NOTICE, Package.swift, Package.resolved,
README.md, Scripts/test.sh. Do not overwrite SDK scaffold root policies.
Both example packages have identical symbolic-link blobs (mode 120000,
ea227b1e...) at their ExampleSupport/ExampleCatalog.swift paths, but the
shared target files differ (Core 06e2a792... conditionally imports CryptoKit
or Crypto; HTTP 9433d2a2... imports CryptoKit). Same symlink bytes do not
establish same resolved source. Reconcile a canonical shared catalog after
preserving both, verify link target/mode, native Linux and actual examples.
ResearchExplorer contains 116 tracked blobs in current Core snapshot, macOS27
UI package and separate dependencies. [Core #50](https://github.com/ThorFuchs/Swift-MCP-Server/issues/50)
is still open; earlier external extraction counted 111 files on a different
snapshot, not proof of parity today. Keep all 116 in preservation inventory,
do not move UI app into SDK shipping graph or remove donor copy before its
own external Examples qualification. Preserve source licenses and reference
upstream notices; current root LICENSE identical and donor NOTICE snapshots
already kept in SDK scaffold. Final combined NOTICE/SBOM still open.

## 5. Platform and dependency blockers

- Swift 6.4/macOS15/iOS18/Ubuntu ARM64+x86_64 is fixed target; actual supported
  capabilities differ. Subprocess 1.0.2 declares iOS 99.0 and is imported
  unconditionally by MCPClientStdio in donor. Test real independent iOS
  consumer resolution, link and runtime without a subprocess product. Do not
  change upstream platform requirements or claim mobile STDIO. If a single
  manifest cannot isolate desktop graph, document alternative distribution
  layout without giving up monorepo or platform contract.
- HTTP main has macOS27 floor. Crucial: official SwiftNIO 2.105.2
  [SelectorGeneric.swift](https://github.com/apple/swift-nio/blob/b003027fc38b649a43e9aad77c3d4e4a2c5b6997/Sources/NIOPosix/SelectorGeneric.swift)
  enables early EOF only on macOS27+ and TCP-eligible channels; older macOS
  and other Darwin platforms explicitly return false. Do not infer macOS15
  or iOS18 disconnect behavior from H1. Need real floor and current device/
  OS witnesses of early disconnect or alternative bounded cancellation and
  teardown that meets approved contracts. No silently masked tests or raised
  platform floor. Foreground mobile server LAN consent, authenticated sharing,
  controlled background transition and recovery remain new host integration
  proofs. iOS client suspend/reconnect must not assume persistent SSE.
- 28 external identity projection (not resolved), five candidate deltas:
  SQLite 1.2.0, JSON 1.10.0, Collections 1.7.5, Async Algorithms 1.1.7,
  official HTTP server 0.5.0. HTTP currently exact Collections1.6.0 because
  BasicContainers borrowing iterators changed; Core's 1.7.5 is a lock
  selection, not necessarily a hard requirement. Qualify isolated alternatives
  and exact combined graph; no unproved newest pin. Internalize Core, remove
  mutable branch dependency, no raw backend revision in final versioned
  consumer graph. H3 0.5.0 optimized metadata link failure remains unclosed;
  do not ship deprecated backend workaround. G0 resolution passed, G1.1
  B Debug passed, full R2/JSON1.10.0 native receipt not observed on issue14.
- Cross-platform compilation alone is not runtime or versioned consumption.
  Choose pinned Ubuntu LTS and toolchain digest, qualify ARM64/AMD64 and
  both Apple floors/current platforms with actual product closures.

## 6. Development overlays and ownership

Main snapshots are baseline for mapping, not all available work. See
branch-deltas.json for exact comparison path inventories and linked receipts.
Core A2.2b.2 integrated and postmerge CI accepted; A2.2b.3d combined candidate
not integrated, A2.2c and A2.2d both change Client.swift and require serial
reconciliation/current-main combined tree. PR65 D1.2 has scoped native Core
evidence but latest E3.1 witness timed out before test start/zero POSTs;
Release and external gate open, infrastructure cause not established.
A2.3 GREEN3b scoped Tasks passed with eight retained Skills REDs; GREEN3c
candidate pending native. Preserve audit tests and fixture changes as units.
On HTTP, H1/H2 main are historical GREEN (native macOS27 Debug/Release,
Linux ARM64 compile/link only). B3 CT01 external accepted on historical
graph; select only verified typed Core compatibility changes to
HTTPClientTransportTests.swift and SwiftConformanceClient/ClientMain.swift.
Do not import B3 NativeListenerTests or old pins wholesale. H3 probe, H4
diagnostic seam and H5 catalogs/tools are not merged. No double production
development; owner changes only after explicit per-module handover.

## 7. Proposed decision gates and next work

| Gate | Owner | Required before admission |
| --- | --- | --- |
| U00-A review | Control Tower | Accept ownership, every disposition, collision and gap; agree no discarded evidence |
| U00 preservation | Control Tower/maintainer | Both full Git mirrors/bundles verified, refs/tags and restore proof, local return evidence custody, independent bytes/modes and license manifests |
| U01 | SDK | Actual Swift6.4 scaffold run, review exact head, runner admission |
| U02.1 | SDK | Minimal platform/product resolver probes: iOS18 without subprocess, desktop STDIO, macOS15, Ubuntu ARM64/x86_64 |
| U02.2 | SDK + donors | Resolve controlled graph arms, JSON/SQLite/Collections/Async Algorithms; H3 versioned backend and optimized external links |
| U03 | Core donor -> SDK | Exact targets, tests/resources/frozen reference, native closure, accepted current-main deltas |
| U04 | HTTP donor -> SDK | Exact 4 products, CS3 migrations, H3/H4/H5/A2.2b.5; mobile floor disconnect proof |
| U05 | SDK | Production MCPInProcess RED/GREEN, no testing dependency, shared-core lifetime proof |
| U06 | SDK | All four deployment profiles and platform runtime matrices, actual external consumers |
| U07/U08 | Control Tower | Final reconciled donors, exact combined tree/graph, full CI/referees, DocC, security, API, license, explicit release admission |

No build, backup, import, workflow dispatch, merge, tag, public visibility
change, donor archive or source edit is authorized by this report. The initial
scaffold PR remains independent; this audit is a documentation/metadata-only
stacked review. User/maintainer decisions are requested for proposed routing
and ownership, not for relaxing any platform or required deployment profile.
