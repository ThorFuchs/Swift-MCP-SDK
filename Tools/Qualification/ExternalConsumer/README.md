# Independent RC1 development consumer

**RUNTIME_PASS_SCOPED on the recorded development host.** Resolution followed by separate Debug and Release build, link and execution passed on the exact candidate and host documented in the [native execution receipt](../../../Docs/Migration/FirstIntegration/RC1-NATIVE-EXECUTION.md). This package is a qualification fixture, not an SDK product or a released-version consumer. It uses public SwiftPM library products and pins the development SDK commit `07317eece78f15de8556014744905e3261329338`. It has no `@testable` imports or SDK testing-transport products. Its first increment exercises a real Client and Server through `MCPInProcess` and an actual loopback `MCPHTTP` listener/client, including discovery, Tools, Resources, Prompts and joined shutdown. It does not yet cover STDIO, HTTPS, protected-resource OAuth A1–A5, Tasks, Skills, cancellation, physical backpressure or any release/platform admission.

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
| STDIO server and client | NOT PREPARED; use public desktop-only products and real process/descriptor ownership. | macOS and Linux ARM64/x86_64 Debug/Release runtime evidence. |
| HTTPS, protected-resource and OAuth A1–A5 | NOT PREPARED; use host-owned credentials and a controlled issuer or approved external test environment. | Real trust, authorization, refresh/persistence and minimum-runtime/profile evidence. A6 remains deferred. |
| Tasks and Skills | NOT PREPARED; use current claimed product boundaries and real transports. | Preserve nine official Tasks successes and one upstream skip; full Tasks admission remains Wave 2. |
| Cancellation, shutdown and ownership | Session and listener close checks passed on the development host; cancellation and stalled writers are NOT RUN. | Prove applicable cancellation, join and physical writer suspension separately. |

A successful narrow consumer must not be reported as completion of the other rows. Linux, physical Apple devices, minimum OS runtime and final version-based resolution require their separately authorized hosts and identities.
