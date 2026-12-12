# Independent RC1 development consumers — P04 candidate

**PREPARED_NOT_RUN on the current SDK.** The previous scoped runtime receipts
remain valid only for their exact historical SDK/fixture commits: see
[development-host receipts](../../../Docs/Migration/FirstIntegration/RC1-CONSUMER-EXPANSION.md)
and [P04 contract and evidence](../../../Docs/Release/Proposals/RC1-P04-CONSUMER-CLOSURE.md).
The current template deliberately has a zero revision placeholder. Do not resolve
or run the template directly. Use a clean checkout of the explicitly selected
and reviewed SDK commit, with its committed Package.resolved. Do not use a
floating branch name or infer that the latest commit is admitted.

```sh
# Set SDK_SHA to the exact approved development candidate SHA.
# Check host reservation, toolchain and disk guard before native work.
python3 -B Tools/Qualification/ExternalConsumer/prepare.py --sdk-revision "$SDK_SHA" --root-lock Package.resolved
# Set CONSUMER_DIR to the printed fresh external directory.
swift package --package-path "$CONSUMER_DIR" resolve
python3 -B "$CONSUMER_DIR/audit-resolution.py"
swift run --package-path "$CONSUMER_DIR" --disable-automatic-resolution --jobs 2 -c debug RC1TypedConsumer
swift run --package-path "$CONSUMER_DIR" --disable-automatic-resolution --jobs 2 -c release RC1TypedConsumer
python3 -B "$CONSUMER_DIR/audit-resolution.py"
```

Record actual resolution, toolchain, logs and before/after audit. A lock seed
alone is not evidence. The audit reconstructs prepared fixture source from the
resolved SDK checkout and records absent root pins separately. A direct fixture
dependency version mismatch fails closed; update the fixture deliberately when
admitting a new root graph. Existing independent direct/HTTP, STDIO and
extension executables remain; run the raw STDIO verifier and updated HTTPS
verifier separately on approved hosts. The HTTPS verifier now requires
established step-up retirement/no replay, explicit fresh context, typed
resources/prompts and JSON/SSE parity markers, alongside the prior controls.
The minimal HTTP executable accepts an explicit endpoint; it only discovers,
never executes tools, and requires separate host authorization for network use.
Do not infer mobile or independent minimal package resolution from this
multi-executable fixture.

The two isolated local harnesses can be reproduced without native SDK resolution:

```sh
cd Tools/Qualification/ExternalConsumer
python3 -B Tests/test-candidate-identity.py
OUT=$(mktemp -d)
swiftc -swift-version 6 -parse-as-library Sources/RC1TypedConsumer/CatalogWalkBudget.swift Tests/CatalogWalkBudgetHarness.swift -o "$OUT/catalog-debug"
"$OUT/catalog-debug"
swiftc -swift-version 6 -O -parse-as-library Sources/RC1TypedConsumer/CatalogWalkBudget.swift Tests/CatalogWalkBudgetHarness.swift -o "$OUT/catalog-release"
"$OUT/catalog-release"
```

These are scoped harnesses only. For the historical instructions and evidence
below, check out their original source commit; do not use the historical
preparation command with this candidate. No release-version consumer or
final platform/Apple qualification is implied.

---

## Historical development-consumer description (preserved verbatim)

# Independent RC1 development consumer

**RUNTIME_PASS_SCOPED on the recorded development host.** Resolution followed by separate Debug and Release build, link and execution passed on the exact candidate and host documented in the [native execution receipt](../../../Docs/Migration/FirstIntegration/RC1-NATIVE-EXECUTION.md). This package is a qualification fixture, not an SDK product or a released-version consumer. It uses public SwiftPM library products and pins the development SDK commit `07317eece78f15de8556014744905e3261329338`. It has no `@testable` imports or SDK testing-transport products. Its first increment exercises a real Client and Server through `MCPInProcess` and an actual loopback `MCPHTTP` listener/client, including discovery, Tools, Resources, Prompts and joined shutdown. Separate STDIO, synthetic-loopback HTTPS/OAuth, and representative Tasks/Skills witnesses have now passed Debug and Release on the recorded development host; physical backpressure and release/platform admission remain separate.

Copy it outside the SDK checkout and seed its lock from the exact root lock. The seed is an input to resolution, not evidence that SwiftPM resolved those versions:

```sh
python3 Tools/Qualification/ExternalConsumer/prepare.py --root-lock Package.resolved
# Use the printed external directory as CONSUMER_DIR.
swift package --package-path "$CONSUMER_DIR" resolve
python3 "$CONSUMER_DIR/audit-resolution.py"
swift run --package-path "$CONSUMER_DIR" --disable-automatic-resolution --jobs 2 -c debug RC1ExternalConsumer
swift run --package-path "$CONSUMER_DIR" --disable-automatic-resolution --jobs 2 -c release RC1ExternalConsumer
```

Run only after checking active local builds and reserving sufficient storage; use the established 4-GiB disk guard. The audit must pass before any build: it rejects a different SDK revision, changed root pins or unexpected dependencies, and explicitly lists any root dependencies absent from the consumer graph. Preserve the actual SwiftPM resolution, audit and build/run logs, exact toolchain, remote identity and lock hashes. Never silently accept a changed dependency graph. A private-repository credential or network block is an infrastructure HOLD, not a consumer pass.

After the Control Tower approves a release identity, prepare a separate fresh consumer using the exact approved version requirement, resolve its graph, audit it against the approved release lock, and run the complete product/profile matrix on the authorized native hosts. Do not create a tag or change SDK version requirements to manufacture this stage.

| Consumer witness | Stage 1 candidate | Stage 2 release / missing work |
|---|---|---|
| Direct Client + Server; Tools, Resources, Prompts; joined session | Debug and Release runtime PASS_SCOPED on arm64 macOS 27.3 at SDK `07317ee`; exact graph and receipts are recorded. | Repeat against approved version and applicable native platforms. |
| HTTP loopback Client + Server; same catalog; joined listener | Debug and Release runtime PASS_SCOPED on arm64 macOS 27.3 at SDK `07317ee`; exact graph and receipts are recorded. | Add trust, cancellation and backpressure; repeat on applicable hosts. |
| STDIO server and client | Debug and Release runtime PASS_SCOPED on arm64 macOS 27.3 at SDK `07317ee`; independent processes, out-of-order correlation, raw framing, cancellation, joined shutdown and relevant zero owners. | Minimum macOS and Linux ARM64/x86_64 Debug/Release runtime evidence; final version-based consumer. |
| HTTPS, protected-resource and OAuth A1–A5 | Debug/Release PASS_SCOPED on arm64 macOS 27.3 for local synthetic issuers and explicitly configured trust, with wrong trust/issuer/resource controls, PKCE, bounded step-up, refresh, in-memory store and migration. | Real identity providers, durable host storage, in-flight cancellation, minimum runtime, native profiles and full security admission. A6 remains deferred. |
| Tasks and Skills | Debug/Release PASS_SCOPED on arm64 macOS 27.3 through public products, InProcess and HTTP loopback; synthetic task polling/input/cancellation, Skill verification and SQLite committed reopen. | Native platform runs, physical backpressure and broader product admission. Preserve nine official Tasks successes and one upstream skip; full Tasks admission remains Wave 2. |
| Cancellation, shutdown and ownership | Session and listener close checks passed on the development host; STDIO and cooperative in-flight HTTPS cancellation passed on the recorded host; physical writer suspension remains NOT PROVEN. | Prove applicable cancellation, join and physical writer suspension separately. |

A successful narrow consumer must not be reported as completion of the other rows. Linux, physical Apple devices, minimum OS runtime and final version-based resolution require their separately authorized hosts and identities.

The dedicated STDIO executable and raw framing verifier are separate witnesses; fixture source is commit `ca000fd2671008f10663a6ccde6346c42c0df0d4`, with SDK revision still `07317ee`. No test-support products or `@testable` are used. Build/run evidence is in the [consumer receipt](../../../Docs/Migration/FirstIntegration/RC1-CONSUMER-EXPANSION.md).

The HTTPS fixture explicitly declares the already-locked AsyncHTTPClient 1.35.0 so its host owns and closes the public client passed into SDK initializers; no SDK pin or graph changed. Create a short-lived certificate for `localhost` and `127.0.0.1` in a private directory, use it only as the test client's trust anchor, and never install it into the system trust store. After resolution/audit and separate Debug/Release builds, run `verify-https-oauth.py` with the matching executable, synthetic certificate and key, and a new existing private output directory. The [receipt](../../../Docs/Migration/FirstIntegration/RC1-CONSUMER-EXPANSION.md) records the exact source identities, invocations and limitations. The synthetic user agent and local issuers do not replace real provider, browser or persistent-storage qualification.
