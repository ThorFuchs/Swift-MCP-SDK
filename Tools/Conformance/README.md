# Official MCP conformance

`Scripts/conformance.sh` runs the pinned `@modelcontextprotocol/conformance` referee for the Swift SDK server and client. It never substitutes a separate protocol engine or changes the frozen `2026-07-28` requirements: 37 required server and 32 required client scenarios, plus 13 and 7 respectively unscored diagnostics. Three server and four client Skills scenarios run separately as additional diagnostics. An unscored or skipped case is not a required pass.

Requirements are Node.js 24+, Swift 6.4 and macOS 15 or later. A build on a newer macOS is not proof of actual macOS 15 runtime. Install the exact referee once from this directory using `npm ci --ignore-scripts --no-audit --no-fund`. The fixture has its own independently resolved lock, whose shared pins must be reviewed against the root lock.

```sh
Scripts/conformance.sh smoke debug       # one server and one client case
Scripts/conformance.sh server debug      # official frozen server requirements
Scripts/conformance.sh client debug      # official frozen client requirements
Scripts/conformance.sh extensions debug  # seven separate Skills diagnostics
Scripts/conformance.sh all debug         # server, client, then diagnostics
Scripts/conformance.sh all release       # separate optimized evidence
```

The official client requirements runner executes scenarios concurrently. The outer runner executes the legs sequentially and refuses to start a fixture build or client suite when another Swift build or test is active. Assess host capacity before a full run. No expected-failures baseline is used. A missing, skipped or failing additional Skills diagnostic yields a non-zero HOLD while remaining separate from the official required pass rate.

Results, fixture logs, per-scenario checks, command records and dependency identities are written under `.build/conformance/<run-id>/` with private permissions; they can contain synthetic OAuth context and must not be published raw. The server binds to loopback on a dynamic port, publishes a nonce-bound readiness record and must join its services and release its owned activity on shutdown.

`ConformanceFixture` uses the real production server, HTTP transport, Tasks and Skills products. Its task registrations and runtime support synthetic Tasks diagnostics; those diagnostics remain optional and do not establish full Tasks conformance. The client fixture uses the real client, HTTP and OAuth components and rejects a requested protocol version that differs from the SDK's fixed `2026-07-28`. See [fixture provenance](SwiftFixture/PROVENANCE.md) and the [integration kickoff](../../Docs/Release/CONFORMANCE-INTEGRATION-KICKOFF.md). Official wire-role conformance does not qualify STDIO, MCPInProcess, physical writer suspension, product-specific extensions, minimum runtime or release.

The independently accepted required wire-role results, per-scenario classifications, evidence identities and separately unadmitted optional capabilities are recorded in [the conformance results](../../Docs/Release/CONFORMANCE-RESULTS.md).


## Portable runner candidate (Wave 1; pending native qualification)

The existing official runner retains the five modes, frozen 37/32 required
and 13/7 unscored scenario inventories, seven Skills diagnostics, fixture
executables and referee version. Node.js 24+ and Swift 6.4.2 are required
for this candidate. macOS 15+ reports Xcode and memory pressure; native
Ubuntu 24.04 x86_64/aarch64 reports kernel and Linux memory PSI when
available. Missing PSI is explicit, not a synthetic pass. Host probes do
not establish minimum-runtime or physical-machine qualification.

Linux requires the existing pinned npm install first, in Tools/Conformance:
```sh
npm ci --ignore-scripts --no-audit --no-fund
cd ../..
python3 -B Tools/Conformance/linux-supervisor.py smoke debug --preflight
Scripts/conformance.sh smoke debug
```
Only execute with explicit operator approval, a clean isolated exact
candidate, exclusive native host, 16 GiB entry/4 GiB live capacity.
The preflight is read-only except normal tool invocation and verifies
entry capacity, clean source and installed referee presence; the Node
host probe still runs at execution. The Linux supervisor reuses the
existing pinned subreaper/pidfd helper from PR #30, captures outer exit,
reason, descendant join, minimum sampled free bytes and digests under
.build/conformance-supervisor. Its separate 3-hour host envelope does
not alter per-scenario or SDK deadlines. Private logs are not published.
The Node command guard treats capacity observation errors as HOLD/failure
rather than ignoring them. Native Linux ownership/fixture behavior and
macOS regression are NOT_RUN until tested. No automatic CI or new host.

The final summary adds formal required and optional scenario
dispositions without changing actual command exit, whole-run status or
admission. Missing formal legs are NOT_RUN, warnings preserved, optional
failures/skip/harness errors keep an overall HOLD if required work and
commands otherwise succeed. A required pass is not release admission.
Historical output remains unchanged. Shared pin identities (including
source) and exact source/locks are checked. Actual clean checkout graph
audit, independent raw receipt review and final integrated Shipping
Graph are still separate release gates. No second referee or protocol
implementation.

Offline tests: `node --test Tools/Conformance/host.test.mjs Tools/Conformance/results.test.mjs`.
They are synthetic host/result controls, never native SDK evidence.
