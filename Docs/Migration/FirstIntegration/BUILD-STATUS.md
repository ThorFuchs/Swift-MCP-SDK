# Integrated SDK development checks

> This is the initial integration snapshot. See [the later direct-delivery results](DIRECT-EVENT-RESULTS.md) for the authorized Core seam and its separate tests.

These are local development observations on Apple Swift 6.4.2, arm64 macOS 27.3, Xcode 27.2. They are not native release qualification, donor cutover, platform admission or RC1 approval. The source-conservation commit is `75772b8a344be8eef045fa9b15948d2629b18654`. The graph/source checkout at the later checks was `8d8f6354d3997ec55c4246f70e8c6457d2464de9` (tree `5f16446b7a8d966f1ecbe1426cabee5db42f6b76`). The full root build ran at `14859c2f41ea019d244c5c8be6adeee6a8285fe1` (tree `7daedec1dd86a2da0785ef05ca8e3f1d2ec06f4a`). The first protocol and HTTP builds started at the preceding graph commit with fixture/lock changes uncommitted; `Sources`, `Tests`, `Reference`, `Contracts` and the root manifest are unchanged at the later checkout. See [development-checks.json](development-checks.json) for exact commands, exits, timing and local log hashes.

| Check | Result | Scope |
|---|---|---|
| `swift package dump-package` | PASS | 19 products, 21 source targets, 20 inherited test targets |
| Source-conservation checker | PASS | 579 origin records checked against Git blob, mode and SHA-256; inventory sets match the evaluated manifest |
| Resolution | PASS, resolution only | 28 checkout HEADs match the provisional lock and have no tracked changes |
| Four example/fixture manifest dumps | PASS | Manifest evaluation only; nested lockfiles and runtime remain unqualified |
| Debug target `MCPProtocol` | PASS | Core protocol target and dependencies |
| Debug target `MCPServer` | PASS | Core server target and dependencies |
| Debug target `MCPHTTPClient` | PASS | HTTP client target and dependencies |
| Debug target `MCPClientAuthorization` | PASS | HTTP authorization client target and dependencies |
| 13 additional inherited Core product targets | PASS | Individual Debug builds at `4506691ea4ef24a3c434d2d4488d4ed79e671d84`; all 28 dependency checkouts remained unchanged |
| Debug target `MCPHTTPAuthorization` | BLOCKED | Depends on the HTTP server target; not separately run |
| Debug target `MCPHTTP` | FAIL | Donor backend APIs are available only on macOS 27; the root manifest preserves the approved macOS 15 floor |
| macOS 27 diagnostic `MCPHTTP`, `MCPHTTPTests`, `MCPClientAuthorizationTests` | PASS, compile only | Separate checkout with only a diagnostic platform-floor change; no tests executed |
| macOS 27 diagnostic `MCPHTTPClientTests` | RED then GREEN, compile only | Two typed-Core API errors; the exact [B3 test adaptation](compatibility-adaptations.json) preserves assertions and compiles |
| Full root `swift build --disable-automatic-resolution --jobs 2` | FAIL | Same macOS 27 HTTP backend availability conflict; 28 checkout identities and the lock remained unchanged |
| Root `swift test --filter MCPProtocolTests` | FAIL before tests | SwiftPM builds the HTTP server target, hitting the same platform availability error |
| Unchanged inherited `MCPProtocolTests` in an isolated local consumer | PASS | 24 tests in one suite; 11 copied test/schema files checked against the conservation record, and all 28 pin states matched the root lock |

The isolated test run used a temporary package depending on the local integrated SDK and the unchanged inherited `MCPProtocolTests`, not the complete root test suite. Its manifest, lock and raw output remain private local evidence; only their byte counts and hashes are recorded in the machine-readable receipt. The root build/test failures are retained and are not converted into a platform waiver.

The first resolver selected Swift-SQLite 1.5.0; a separate, recorded resolution selected the Core donor's 1.2.0. Other graph differences from the donor locks are documented in [DEVELOPMENT-GRAPH.md](DEVELOPMENT-GRAPH.md). The HTTP donor's provisional raw backend revision, H3 optimized linking, official version-based graph, mobile and minimum-runtime support, Linux, release consumers, donor gates and preservation admission remain open.

To prepare the same isolated protocol witness without modifying the SDK or deleting an existing directory, run `python3 -B Tools/IntegrationChecks/prepare-protocol-probe.py /path/to/new/probe`, then run `swift test --disable-prefetching --skip-update --jobs 2` in that directory. The preparation tool verifies the copied inherited test/schema files against the conservation ledger and the starting lock against the recorded resolution; it does not run tests. This remains a scoped witness, not a root-suite pass.

The macOS 27 diagnostic used a separate checkout at `6a65faccceda0bd88abc990b74f280f78d03ffd9` with the root manifest's macOS floor changed only in that checkout. Its 28 dependency pins were byte-identical to the integrated lock. After the exact B3 test adaptation, its `Sources` and `Tests` directories matched the integration branch at `5901e4332c7903130020238d492bbc6f33f8529d`. This is a compilation diagnostic, not support at the SDK floor or a runtime test.

The individual development checks built 17 of the 19 inherited public product targets. The 13 additional targets and their separate command receipts are listed in the machine-readable record. `git diff --check` over the exact source-conservation commit reports inherited whitespace in 12 conserved files; it is retained to preserve donor bytes. The adaptation commits after source conservation pass `git diff --check`.
