# U00-E — Platform portability and admission audit

Status: STATIC_AUDIT_PREPARED / REVIEW_REQUIRED. 2026-11-30.
Base 820861a38ff506fc4c9d3701477eb799f324b063. No runtime source, locks, CI jobs or donor refs modified.

## 1. Facts from exact source

- Unified scaffold, Core and Swift-JSON manifests already declare macOS 15 /
  iOS 18 and tools 6.4. HTTP donor still declares macOS 27 only.
- Both inspected swift-http-server manifests (current revision and 0.5.0)
  declare macOS 15 / iOS 18. This is manifest evidence, not proof of
  resolved transitive availability or successful Release link. HTTP currently
  selects HTTP/1.1, not HTTP/2. Current backend revision and Core branch
  requirements cannot be published as the final version-only graph.
- swift-subprocess 1.0.2 explicitly declares iOS 99.0. Core's MCPClientStdio
  target and MCPClientTests depend on it. Do not mask the dependency floor
  or delete desktop tests. Separate portable tests/desktop tests after
  conservation; prove actual product resolution and link without subprocess.
  MCPStdio server uses native SystemPackage file descriptors; both stdio
  products and MCPServiceLifecycle remain desktop/server-only.
- Swift-SQLite 1.2.0 declares the desired Apple floors, but its CSQLiteSwift
  edge and C flags are Linux-specific. Treat MCPTasksSQLite as native; do
  not claim WASI or browser persistence. MCPTasks already has TaskStore.
- Crypto imports in Pagination, RequestStateProtector and Skills use CryptoKit
  if present, Crypto otherwise. Manifest Crypto edges are Linux-only today.
  Inspected swift-crypto 4.5.2 explicitly includes Platform.wasi and WASI
  BoringSSL configuration. Probe .wasi edges in actual consuming graph;
  keep vetted crypto and verified entropy, never substitute insecure stubs.
- ClientTransport.exchange already abstracts complete encoded request/response
  bytes and awaited receive/backpressure. Current MCPHTTPClient and OAuth
  Support import AsyncHTTPClient/NIO; they are not browser-ready unchanged.
  Server/Client/TaskRuntime import Synchronization/Mutex; TaskRuntime uses
  SystemRandomNumberGenerator and Int time conversions. MCPProtocol has
  frozen schema resources. MCPSkills enumerates FileManager directories and
  hashes bytes. These are concrete porting checks, not observed compile failures.
- RequestID is an exact JSONNumber or ScalarText, not a machine Int or Double.
  RequestBudget uses UInt64 cumulative work; resource capacities use Int.
  Audit every actual narrowing, time/cursor/ID representation, default
  profile and overflow on wasm32. Preserve exact wire semantics; do not
  clamp wire ranges, skip validation or weaken cumulative budgets.
- Swift-JSON 1.10.0 was published 2026-11-26, exact commit 564ca8ce5ea057edc847666c4223da20084fc59c.
  The official release reports 82 WASI qualification subprocesses and
  2,046 passing test-method executions across scoped Debug/Release
  Node/WasmKit consumers and Node root suites. It retains macOS15/iOS18
  and ARM64/x86_64 Linux qualification. Historical prepublication document
  retains its earlier RED (Int overflow); the release report records
  fixed-width Int64 and final qualification. No performance pass (explicit
  1.10-only exception). Reuse its policy/runner patterns, not inherited
  MCP admission. Actual SDK asset and host identities must be verified.

See platform-admission.json: 20/20 planned native products, two internal
targets, 37 exact source anchors, scoped external evidence
and eleven proposed gates. Selected manifests/declarations, not exhaustive
source-wide availability analysis or evaluated transitive graph.

## 2. Native floor and distribution

Use one canonical engine with layered distribution: portable Protocol,
Client, Server, extensions and direct transport; native HTTP, STDIO and
SQLite; optional Apple adapters. Prefer one SwiftPM package if real
independent consumers resolve, build and link. If unused product dependencies
still raise iOS or WASI effective floors, separate minimal versioned
portable/desktop/native integration packages in the same repository.
Avoid duplicated sources, dependency cycles or umbrella reexports.
Traits/conditional target edges alone are insufficient. U02 must prove
the evaluated graph with fresh external consumers rather than infer
availability from Package.swift. Pin official versions and check all actual
checkout trees, not just lock text. No private local dependency mirrors in
published package requirements; diagnostic overlays are scoped only.

Compile/link against deployment triples with the modern SDK:
arm64-apple-macosx15.0, arm64-apple-ios18.0 and
arm64-apple-ios18.0-simulator, plus actual minimum OS runtime evidence
on macOS15, iOS/iPadOS18 simulator and devices as applicable. Xcode's
availability diagnostic is not an execution witness; do not claim a floor
if old runtime unavailable. Retain macOS27 control; no requirement that
Xcode27 runs on macOS15. Build once on suitable build host and execute
supported artifacts on the minimum runtime. Audit all new 27-only APIs,
import boundaries, linked frameworks/symbols and application entitlements.
No Foundation Models obligation for baseline; adapters separately gated.
Ubuntu 24.04 LTS first and 26.04 secondary are proposed initial runtime
lanes (official Swift distribution available, pin exact image/digests
before execution). Require actual ARM64 and x86_64 Debug/Release behavior
including socket/TLS/OAuth, subprocess, SQLite and in-process; not the
existing Linux optimized compile-only result. Intel macOS scope remains
an explicit review item, not inferred or silently discarded.

Mobile: remote HTTPS client; local direct transport; real HTTP loopback;
foreground listener with explicit authorization and local-network consent
where applicable. Host owns app lifecycle, permission prompts and teardown
on background. Test restart, two origins, cancellation, capacity recovery
and shared Server isolation. No arbitrary private ATS exceptions, persistent
background SSE or unrestricted daemon promise. Loopback is not proof of
principal identity. Apple native host adapters use actual OS availability.

## 3. HTTP migration: remove dependency on Early EOF, not semantics

H1.4 PR #29 run 46489445845 reports full HTTP SDK 117/117 in Debug/Release
and five focused tests each plus NIO saturation with an isolated revert of
#3783 from 2.105.2. The normal referee ran in ordinary pinned-NIO jobs;
do not count it as referee qualification without the patch. Raw patch/receipt
custody still needs review. The tightened runner at a4e56a2a79ad9ee3829533cac7902dafb7839110, run
46515207746, was still in progress at review. SwiftNIO 2.105.2 remains the
latest observed release; maintainer announced revert, no actual version chosen.
Do not downgrade away unrelated fixes, invent a release version or adopt
a permanent patch. Preserve old H1.3 evidence and H1.4 research branches.

The current candidate commits HTTP 200 after a 500ms maximum wait for a
frame; that is NOT proof that envelope, schema, authorization, scope and
method validation have completed. A delayed mandatory 400/403/404/other
rejection cannot be converted into a 200 SSE merely because a timer fired.
Add a real admission/status authority barrier (public Core seam if needed
and approved in the Core donor); retain exact terminal/error behavior.
Alternative conservative minimum: ordinary JSON response and mandatory
subscriptions/listen after actual ACK; do not advertise general SSE if
its offered behavior is unqualified. Existing H1 product-level JSON
pre-head cancellation/one-second checks must be preserved or explicitly
re-scoped with user approval and witnesses; do not silently substitute
SSE tests. Do not equate half-close with full disconnect. Heartbeat interval
is a probe cadence, not a hard detection guarantee. H4 head/static/body/end
write cancellation/join and client physical SSE cancellation remain gates.
Test FIN/full close, half-close that still receives response, reset,
no-spin saturation, quiet subscriptions, pre-head and pre-ACK behavior,
pipelining, slow validation/error, TLS and actual IPv4/IPv6. Use explicit
barriers not timing guesses, no subsequent writes after observed closure.
Require exact official released NIO containing safe behavior and official
swift-http-server release (H3 optimized link), full Debug/Release SDK,
fixtures and strict referee on that same no-patch graph. Then qualify
minimum Apple runtimes, not only macOS27. No claim that every existing
blocker is solved or all protocol requirements pass.

## 4. Selective Wasm target

W0: MCPProtocol + package-private MCPJSONSchemaAdapter as first exact-wire
and schema validation consumer. Swift.org full-language wasm32-unknown-wasip1
SDK matched to toolchain. Reuse Swift-JSON's 6.4.2 SDK identity and resource
preopen patterns; verify actual installed digest and toolchain. Official
setup guide now shows 6.4.3; do not implicitly move the native baseline.
W0 exercises bytes, scalar identity, frozen schema resources, exact numeric
IDs, malformed input, missing resource and budget failure; independently
resolve/build/link/run minimal consumers in WasmKit and Node. Resource
access must be scoped to required verified bytes, missing resources fail
without a trap. No blanket WASI host filesystem preopen. Node WASI is not
a security sandbox. No need for Embedded Swift or wasm threads.

W1: same MCPClient, MCPServer and production MCPInProcess (new), task
runtime/typed clients and test support. Audit Mutex availability and actual
cooperative scheduling, not merely actor syntax; cancellation across
suspension, reentrancy, stream sink backpressure, terminal accounting and
joined ownership. Test monotonic clock, cryptographic entropy and
resource loading; exact known-answer hashes/MACs, nonce, failure on
unavailable entropy, no browser-exposed server secrets. Bound allocation,
stack, work, host memory; distinguish logical work from elapsed time or
host RAM. UInt64 work counters and fixed-width wire numbers, checked
capacity conversion and no trap at 2^31/2^32/2^53 or signed boundaries.
Do not claim thread preemption or physical parallelism. Native sanitizer
qualification continues separately.

W2: opt-in Skills/catalog/format, client digest verification, Apps
server metadata, Observability. Test no directory authority by default,
explicit preopen, symlink policy and bounded discovery or host-supplied
bytes; keep no remote auto-execution. Apps resource metadata is not
a host UI renderer. No SQLite port, native listener, native NIO HTTP
client, desktop processes or service lifecycle in the current Wasm
product scope. If someday needed, durable WASI or browser store must
satisfy the actual TaskStore recovery contract, not pretend in-memory
storage is durable.

Browser separate from WASI command: later adapter behind ClientTransport,
host Fetch POST and ReadableStream SSE, explicit AbortController and
backpressure, exact bytes rather than JS JSON.parse/Number. Browser
cannot listen as arbitrary TCP server. Cross-origin custom MCP headers,
preflight, exposed WWW-Authenticate, authorization/redirect/origin
policies, cookies and credential/consent handling must be proven. The
browser has no server-held confidential client secret; OAuth needs
explicit host integration and separate proof. No automatic remote tool
execution or storage. Node WASI execution does not prove a browser app.
Real browser and origin-sensitive wire tests mandatory before advertising.
No public new product name or dependency chosen.

## 5. Execution order

PA01/PA02 + PW00: U02 minimal disposable, version-bound consumers and
resolver/isolation probes. First compile then link then run; record exact
source tree, actual dependency checkouts, compiler/SDK/runtime/container,
named successes/failures/skips and raw receipts. Record missing native
hosts explicitly. U00-B remaining evidence custody and U01 native scaffold
admission precede real transplant; do not run donor-owned functional work
in SDK in parallel. PA03 remains HTTP donor work, align with H3/H4/H5 and
A2.2b.5; transplant accepted deltas only. U03/U05 PW01 portable semantic
proof after migration. PA04/PA05/PA06 U06 actual native platform
qualification; PW02 optional products and PW03 separate browser research.
PA07 final release: all four native profiles and agreed minimums, strict
protocol and security evidence, public consumer graph and labels for
actual supported combinations. W0 feasibility before freeze; scope of
optional Wasm runtime release reviewed explicitly, no claim of support
until product runtime evidence. Keep independent Developer Kit scope and
Apple adapter gates. No heavyweight concurrent Studio jobs started.

References:
- https://www.swift.org/documentation/articles/wasm-getting-started.html
- https://docs.swift.org/latest/documentation/wasmguide/porting/
- https://github.com/ThorFuchs/Swift-JSON/releases/tag/1.10.0
- https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/29

No native compile/link/run, resolver probe, implementation, merge,
tag, pin, platform-floor or ownership change follows from this audit.
