# Official MCP Conformance — Integration Kickoff

**Repository:** ThorFuchs/Swift-MCP-SDK  
**Workstream:** RC1 / Official Protocol Conformance  
**Starting candidate:** `255a9c9cf5cd1a8a46028cea56805f30275a6372`  
**Starting tree:** `0e056f6b4ea73913154d1c905fc611cec5923f75`  
**Status:** IMPLEMENTATION READY — CONFORMANCE RUN NOT YET ADMITTED

## 1. Objective

Integrate and operate the official Model Context Protocol Conformance Test Framework against both public protocol roles implemented by Swift-MCP-SDK:

1. MCP Server Conformance.
2. MCP Client Conformance.

The goal is a reproducible, inspectable, exact-version conformance qualification for the dated specification revision `2026-07-28`.

The official framework is the sole normative external referee. Do not implement another conformance engine, duplicate its scenarios, modify its frozen requirements or create a parallel protocol implementation.

Preserve the existing Swift fixtures and production SDK architecture. Complete their integration and make the execution reproducible.

## 2. Immutable reference authority

Official upstream:

https://github.com/modelcontextprotocol/conformance

Reference commit:

`f44482ba17df816d3176962a11cdf36aec9bda00`

Official referee:

`@modelcontextprotocol/conformance@0.2.0-alpha.12`

The package is pinned in:

- `Tools/Conformance/package.json`
- `Tools/Conformance/package-lock.json`

The frozen requirements file:

`Reference/Conformance/requirements/2026-07-28.yaml`

Its Git blob SHA is:

`b0c4f8560429e8f4b6c89833cc0b35405bc004ff`

This blob was independently verified to be byte-identical to the requirements file at the official upstream reference commit.

**Non-negotiable rules:**

- Do not modify `Reference/Conformance`.
- Do not modify the frozen requirements.
- Do not replace the official referee with a locally maintained scenario runner.
- Preserve the upstream LICENSE and historical attribution notices.
- Keep the npm package and package-lock reproducible.
- Record the actual installed package, lock and source identities.

Official references:

- https://github.com/modelcontextprotocol/conformance/blob/f44482ba17df816d3176962a11cdf36aec9bda00/README.md
- https://github.com/modelcontextprotocol/conformance/blob/f44482ba17df816d3176962a11cdf36aec9bda00/SDK_INTEGRATION.md
- https://github.com/modelcontextprotocol/conformance/blob/f44482ba17df816d3176962a11cdf36aec9bda00/requirements/2026-07-28.yaml

## 3. Formal qualification scope

The frozen requirements contain:

| Leg | Required | Not scored | Total |
|---|---:|---:|---:|
| Server | 37 | 13 | 50 |
| Client | 32 | 7 | 39 |
| **Total** | **69** | **20** | **89** |

All 69 required scenarios must pass.

The 20 not-scored scenarios must still be executed and reported. Their classification must be retained:

- Optional protocol extensions.
- Scenarios added after the release.
- Scenarios pending in the reference fixture.

They must never be silently discarded or counted toward the required pass rate.

The official `--requirements 2026-07-28` option is the authoritative scenario selector and scoring mechanism.

Do not use a manually maintained list for the formal requirements run.

### Additional extension diagnostics

Run the following seven Skills scenarios separately:

Server:
- `sep-2640-skills-enumeration`
- `sep-2640-skills-manifest`
- `sep-2640-skills-directory`

Client:
- `sep-2640-client-no-prefetch`
- `sep-2640-client-verify-digest`
- `sep-2640-client-verify-size`
- `sep-2640-client-verify-frontmatter`

These are additional diagnostics, not part of the 69 required scenarios.

The Tasks fixture is present in `FixtureCatalog` and `FixtureTasks`, including a runtime service. Correct the documentation that currently describes Tasks as simply unsupported. Distinguish implemented synthetic diagnostics from formal conformance requirements.

## 4. Target architecture

Maintain one conformance infrastructure under `Tools/Conformance`.

### Server leg

The official conformance runner connects to our standalone `SwiftConformanceServer`.

The fixture must use the actual production products:

- MCPProtocol
- MCPServer
- MCPHTTP
- MCPServiceLifecycle
- MCPTasks
- MCPSkills

The existing `ConformanceFixture` is the shared fixture library.

The server binds exclusively to `127.0.0.1` on a dynamically assigned port.

Its readiness record contains the nonce, PID, URL, protocol version and schema identity. Validate the readiness record before passing the URL to the referee.

Keep the existing lifecycle ownership, graceful shutdown, task-runtime joining and final zero-activity assertions.

### Client leg

The official conformance runner starts its reference test server and launches `SwiftConformanceClient`.

The client adapter uses:

- MCPClient
- MCPHTTPClient
- MCPClientAuthorization
- MCPSkillsClient

The official runner appends the server URL as the final command-line argument and supplies:

- `MCP_CONFORMANCE_SCENARIO`
- `MCP_CONFORMANCE_CONTEXT`
- `MCP_CONFORMANCE_PROTOCOL_VERSION`

Our current Client implementation deliberately pins `Client.protocolVersion` to `2026-07-28` and emits the protocol version in `_meta` and the HTTP header.

It may therefore ignore the environment protocol version, as permitted by the official integration guide, but the fixture should explicitly verify and document that the requested version agrees with the SDK's fixed version.

Audit every required client scenario, especially OAuth. Do not assume that one generic authentication handler proves all authentication requirements. Each scenario must exercise and verify its actual expected behavior.

### Execution topology

One outer orchestrator must execute the two legs sequentially:

1. Server fixture and official server conformance.
2. Client fixture and official client conformance.
3. Additional extension diagnostics.
4. Evidence validation and final summary.

Important upstream behavior:

- The official server requirements runner executes scenarios sequentially.
- The official client requirements runner currently executes selected scenarios concurrently using `Promise.all`.

Do not run both legs concurrently. Do not overlap the client suite with another heavy Swift build.

There is no assumption that the official client runner offers a concurrency limit. Inspect actual host capacity before its full run. If resource limits require bounded execution, propose a small driver that reads the frozen requirements and invokes the official single-scenario mode while preserving exact scored/not-scored classification. Do not patch the referee or introduce a copied scenario list.

## 5. Existing repository findings to resolve

### 5.1 Canonical runner entrypoint

`Tools/Conformance/README.md` currently references:

`Scripts/conformance.sh`

That file does not exist.

The existing scripts are:

- `Tools/DonorScripts/HTTP/conformance.sh`
- `Tools/DonorScripts/HTTP/client-conformance.sh`
- `Tools/DonorScripts/HTTP/conformance_summary.py`

They retain donor-repository path assumptions. Their current root calculation resolves to `Tools/DonorScripts`, not the SDK repository root.

Create one canonical root entrypoint:

`Scripts/conformance.sh`

Support:

- `server`
- `client`
- `extensions`
- `all`

The `all` operation must execute the legs sequentially.

Correct all repository-root, executable, fixture, summary and output paths. Avoid redundant wrapper layers.

### 5.2 Fixture deployment floor

`Tools/Conformance/SwiftFixture/Package.swift` currently declares macOS 27.

The production SDK and HTTP example now target macOS 15.

Inspect the actual fixture source and resolved dependency requirements. If no real macOS-27-only API remains, lower the fixture to macOS 15 and build it with the current toolchain.

Do not silently lower the platform declaration without compiling the actual fixture and its standalone executables.

### 5.3 Fixture dependency graph

Root SDK lock:

- 27 pins
- Hummingbird 2.29.0
- Swift SQLite 1.2.0

Current fixture lock:

- 29 pins
- Old `swift-http-server`
- Old `swift-http-api-proposal`
- Old `swift-mcp-server`
- Swift SQLite 0.2.0

This is a stale resolution and must be reconciled.

Re-resolve the fixture package against the current local SDK package and its actual declared dependencies.

Do not simply copy the root lock into the fixture.

Requirements:

- Remove obsolete old HTTP backend references.
- Remove the obsolete donor package reference.
- Resolve the current Hummingbird-based SDK graph.
- Reconcile Swift SQLite with the actual current package constraint.
- Preserve legitimate fixture-only dependencies.
- Verify all shared package identities and versions.
- Record the complete new fixture lock and graph.

The fixture's direct external dependencies include Swift JSON, Swift Crypto, Swift Log and Swift Service Lifecycle. Retain them only where actual source imports require them.

### 5.4 Documentation consistency

Correct `Tools/Conformance/README.md`:

- Server and client conformance are both in scope.
- Node.js 24+ remains required.
- Swift 6.4 remains required.
- macOS 27 must be reassessed against the actual fixture floor.
- Tasks documentation must match actual fixture registrations.
- The canonical runner path must exist.
- The requirements and diagnostic counts must be accurate.

Preserve `SwiftFixture/PROVENANCE.md` and its upstream identity. Update only inaccurate descriptions of current fixture behavior.

### 5.5 Client scenario selection

The existing donor client script maintains 37 manually listed scenarios.

It contains the 32 required scenarios plus five additional scenarios, but does not include all seven official client not-scored diagnostics.

The six missing official diagnostics must not be silently lost.

Use the official requirements selector for the formal run. Keep Skills and other additional scenarios in a separate diagnostic group.

## 6. Canonical execution commands

The official executable is installed from the pinned npm package.

Installation:

`cd Tools/Conformance`

`npm ci --ignore-scripts --no-audit --no-fund`

Build the two Swift fixture executables using the standalone fixture package:

`swift build -c debug -j 2 --package-path Tools/Conformance/SwiftFixture --product SwiftConformanceServer`

`swift build -c debug -j 2 --package-path Tools/Conformance/SwiftFixture --product SwiftConformanceClient`

Server invocation:

`conformance server --url "$SERVER_URL" --requirements 2026-07-28 --output-dir "$RUN_DIR/server"`

Client invocation:

`conformance client --command "$CLIENT_EXECUTABLE" --requirements 2026-07-28 --output-dir "$RUN_DIR/client"`

Use the actual pinned executable path from `Tools/Conformance/node_modules/.bin/conformance`.

The canonical script must support a Debug-first run and a separately recorded Release run.

Start with one representative server and client scenario before the full suite. Do not claim formal conformance from these smoke runs.

No expected-failures baseline is permitted for formal RC1 conformance. Known failures remain failures and must be visible.

## 7. Lifecycle and evidence

Use an output root:

`.build/conformance/<run-id>/`

Suggested structure:

```text
<run-id>/
    run-manifest.json
    server/
        referee.stdout
        referee.stderr
        fixture.stderr
        results/
        summary.json
    client/
        referee.stdout
        referee.stderr
        scenarios/
        summary.json
    extensions/
        server/
        client/
        summary.json
    final-summary.json
```

The run manifest must contain:

- SDK commit and tree.
- Root Package.resolved SHA.
- Fixture Package.resolved SHA.
- Root and fixture dependency graph identities.
- npm package version and package-lock SHA.
- Exact upstream referee commit.
- Frozen requirements file SHA.
- Swift and Xcode versions.
- Node and npm versions.
- OS, architecture and deployment target.
- Exact commands, timestamps and exit codes.
- Result counts and final disposition.

Preserve per-scenario `checks.json`, client stdout/stderr and server fixture logs.

Explicitly distinguish:

- SUCCESS
- FAILURE
- WARNING
- NOT_SCORED
- SKIPPED
- HARNESS_ERROR

The `wire-schema-valid` checks must be reported. A `wire-schema-harness-error` is a referee/fixture problem and must not be misclassified as an SDK defect.

The server fixture must be shut down with its owned lifecycle. Verify its PID, joined services and zero remaining Core/HTTP activity.

Do not delete raw evidence or caches. Keep sensitive OAuth context, test credentials and raw private logs out of public artifacts. Only sanitized summaries and approved evidence hashes may be published.

## 8. Product coverage boundaries

Official conformance tests the MCP wire roles:

- MCPServer + MCPHTTP.
- MCPClient + MCPHTTPClient.
- Relevant OAuth client behavior.

It does not replace:

- MCPInProcess ownership and session tests.
- STDIO lifecycle tests.
- MCPApps-specific tests.
- Full Tasks extension qualification.
- Skills product-specific tests.
- Physical HTTP writer-suspension qualification.
- Platform minimum-runtime qualification.

Keep these as separate evidence lanes in the product readiness matrix.

The official requirements deliberately contain no authorization-server implementation section. Do not claim authorization-server conformance from the client OAuth scenarios.

## 9. Admission criteria

Formal conformance is eligible for acceptance when:

1. All 37 required server scenarios pass.
2. All 32 required client scenarios pass.
3. All 20 not-scored scenarios have explicit results and classifications.
4. All seven additional Skills diagnostics have separate results.
5. Every required scenario was executed; none was silently skipped.
6. Wire-schema checks pass wherever applicable.
7. No unexpected harness errors remain.
8. Server fixture lifecycle and cleanup are proven.
9. Exact SDK, fixture, referee and requirements identities are recorded.
10. Debug and Release results are independently recorded.
11. Independent review validates the exact final commit/tree and receipts.

A successful conformance run does not by itself admit Linux, iOS device runtime, macOS 15 runtime, STDIO, MCPInProcess or RC1 release.

## 10. CI and release integration

First complete the full local run.

Only afterwards integrate the same canonical script into CI.

Use the pinned npm CLI directly. The current official composite Action does not expose the frozen `--requirements` option and therefore must not silently replace the canonical invocation.

CI must consume the exact same fixture, lock, requirements and orchestration logic as local execution.

Do not create a second CI-only conformance implementation.

## 11. Operating boundaries

- Work only on the current consolidated PR #20 integration branch.
- Keep PR #20 in draft.
- No changes to production SDK APIs or products as part of this tooling integration unless a real conformance failure demonstrates a defect and a separate reviewed implementation change is required.
- No modification of frozen reference material.
- No donor repository changes.
- No broad dependency refresh.
- No expected-failures masking.
- No hosted spending or unapproved runner dispatch.
- No main merge or release.
- Preserve all RED, HOLD and failure evidence.

## 12. Deliverable

Produce a source-bearing implementation checkpoint containing:

- Canonical `Scripts/conformance.sh`.
- Corrected fixture Package.swift and resolved lock.
- Corrected server/client adapters where actual scenario tests require changes.
- Corrected documentation and provenance statements.
- Reproducible Debug server/client conformance execution.
- Per-scenario results and final summary.
- Exact commit/tree and clean worktree.
- Separate PASS/HOLD/NOT_RUN dispositions.

Priority: make the existing infrastructure executable and trustworthy before starting the complete 89-scenario run.

**The objective is official, reproducible MCP conformance—not another test framework.**