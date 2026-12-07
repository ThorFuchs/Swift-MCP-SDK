# S07 package-scoped direct-event delivery

**Status:** development candidate; independent review and production `MCPInProcess` session contract remain open. The maintainer explicitly authorized this narrow package seam and the exact assurance ref deletion in the Codex chat on 2026-12-06. No public product or public SPI was added. The candidate code commit is `ce6cec086c87b368ca533b1d926f5bf101d6b03f`, tree `e8d0a10c4d63e3442d17b5e3f8b7be1df8c0604a`; its base was `a0d6399516225b97e72f3faae96196eec6e06370`.

## Implementation and test-first history

Test-first commit `35b1635905565649fbe9ae844080c90f6ae8bbb3` restored the two reviewed tests with package import spelling. The root `MCPServerTests` target compilation exited 1 because `Server.dispatchInProcessEvents` did not exist. Expanded regression commit `2d0a3b884ef1d650f602098c417d9406bb067203` precedes the implementation commit. The first expanded attempt separately failed to compile because a test instrumentation double returned a value from a void method; this test-only error was corrected and its log retained. No assertion was weakened.

`Dispatcher` now selects a single response or the existing bounded event channel separately from transport diagnostics. The `package` method on `Server` accepts an already admitted ingress and its sink, checks the server owner before observation, reports `.inProcess`, and reuses the existing claim, principal, origin, deadline, budget, cancellation, ownership, terminal coordinator and event channel. The unused internal subscription mode parameter was removed. Existing public signatures and `DeliveryMode` cases remain unchanged. The method is not a session implementation and does not create, own or shut down a transport.

## Actual checks

Host: arm64 macOS 27.3, Xcode 27.2 (27B48), Apple Swift 6.4.2. Two build jobs; no CI dispatch. The root `swift build --disable-automatic-resolution --jobs 2 --target MCPServerTests` exited 0 at the code candidate: **compile only**, not a root test pass.

For executable tests, a separate local SwiftPM package included the actual `MCPProtocol`, `MCPJSONSchemaAdapter` and candidate `MCPServer` source directories, byte-identical copies of the named test fixtures, and path dependencies on the existing locked `swift-json` and `swift-log` checkouts. Its reduced macOS development manifest is not the SDK manifest or the shipping graph. The command `swift test --package-path <private-probe> --disable-prefetching --skip-update --jobs 2 --filter InProcessDeliveryTests` exited 0: eight tests passed, including identity and exact terminal ordering, separate origin closure, foreign/reused/discarded/expired ingress, `.inProcess` diagnostics and both inherited transport overloads, a throwing sink, bounded overflow with a held sink, and active/queued cancellation and joining. All asserted activity counters returned to baseline.

The same isolated package ran `--filter RestorationEvent`: nine unchanged inherited tests in two suites passed, covering legacy event and subscription ordering, overflow, cancellation, quota, principal isolation and terminal races. These 17 executed tests are scoped Core development evidence, not the root suite, a physical writer suspension witness, a minimum-runtime test or a release qualification. The new tests exercise origin-scoped Core ownership, not a production session or its close race.

Before and after the final new-test run, 68 candidate source, fixture and lock files matched byte-for-byte; each matched code commit `ce6cec086c87b368ca533b1d926f5bf101d6b03f`. The additional inherited event test file matched that commit and its private probe copy. `swift-json` was `f2a0d12da7028edfbcb0cb307f19a921a3a12d03`, `swift-log` was `e3da04078777e6a1b72ce19981fbd6539b0847d8`; all 28 root dependency checkout revisions still matched the lock and had no tracked changes. Root lock SHA-256 remains `dd4110a2cd306a2d34fe69d9597e07988251bfdecde6876c9b304a3e2866ed1f`.

An external typecheck against the actual root-built `MCPServer` module failed as expected with `dispatchInProcessEvents` inaccessible due to package protection; this is a visibility control, not an external consumer runtime test. The donor conservation checker passed 579 historical records and 446 current source/test/reference records with four documented adaptations. The integration diff passed `git diff --check`.

## Notification admission witness (2026-12-06)

Test-only commit `a89839bfea26718493501a0bd84e0eecd4c094a4`, tree `47d0676133591449a168bede882c7217f6be8769`, extends `InProcessDeliveryTests` without changing the product or public API. In the same reduced Core-only package described above, `swift test --package-path <private-probe> --disable-prefetching --skip-update --jobs 2 --filter disabledNotificationAdmissionDoesNotCancelOwnedRequest` exited 0 (one test). With a request held open, the test verifies that the same cancellation-shaped notification leaves it active when notifications are disabled, then cancels it when enabled, and that activity returns to idle. This validates a Core prerequisite for the proposed session; it does not implement or qualify that session.

All 68 captured source, fixture and lock files matched before and after the run; the probe test copy matched the committed test. The two dependency checkouts remained at the revisions listed above with no tracked changes. Raw stdout was 455 bytes, SHA-256 `4a5345e9adb6738f62aa6db17d315e0d452d1aab367d7cba0598a458948aa195`; stderr was 286 bytes, SHA-256 `931fd680b41cdaa56fa80e2cdcf0cc67fba408da0adfab8c294aa9ee5e58244a`.

## Retained local log identities

Raw outputs remain private; the following SHA-256 values bind their bytes:

| Observation | stdout bytes / SHA-256 | stderr bytes / SHA-256 |
|---|---|---|
| Test-first compile RED | 161 / `2d42ec46ba6bd89acae0b454f75d08aad922168301a58aec26cfb3ebb3626fd6` | 17,493 / `ff8583b24afee9a0195851116c2943d2ed42d79102e1fc0cac904f7b95524ed4` |
| Expanded test-double compile failure | 0 / `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` | 8,032 / `a18f6d09f20b3af9f1b44c6409eb9f5dac253b16c55c7c3dd6c2fffa1693a1e7` |
| Final eight tests | 1,473 / `ccce944c470958f2339aaa0747858fca1f65541a2b341796a046224080dec3b1` | 267 / `6fd9a4bde60c55ace71181e369b7387b4cfc9455571f729ad39912bffd6e5555` |
| Nine inherited tests | 1,918 / `70a60079121d5ecf102593eabf3f71ba8faf9ebef16adf1352529b11658198fe` | 369 / `e3ca8fa1b94d260da52ecbd314e543844096e6e000be665438f5bf44567ff5f4` |
| Final root target compile | 324 / `e0f0b05a945b6390922f3ca8ac4c25e610bf8adbb84fce357e83cb65e505eb55` | 0 / `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

The isolated manifest SHA-256 is `9d5c0099ce38713bf4f102e7c95be65010953123dc16843bc0d28bcd947a52ef`. The expected external visibility rejection stderr SHA-256 is `5c1e3664ef7acc71687563377132d22b04d1c77f8efee44d324908e885d0c026`.

## HTTP backend investigation

The existing Core-independent HTTP admission and policy code is largely outside the backend imports, but the listener/connection handler, body reader, and response sender/writer directly use `NIOHTTPServer` types in `HTTPTransport.swift`, `HTTPRequestReader.swift`, and `HTTPResponseWriter.swift`. The response mailbox's bounded handoff and timeout/ownership behavior must be retained by any adapter. HTTP tests and the example construct the existing public protected-resource security case using backend `.x509(.pemBytes(...))` credentials.

In the current backend and official 0.5.0, `TLSCredentials` and nested X.509 credentials keep their backing values internal and expose factory methods, not public accessors for the stored key/certificate or reloader. A general conversion of an already-created credential value to another backend therefore cannot be assumed from the public API. The lock already contains SwiftNIO `2.105.2` and transitive `swift-nio-ssl` `2.37.6`; their presence does not establish a lower-floor SDK backend, authorize a manifest change, or prove TLS and authorization behavior. An SDK-owned neutral TLS input and a source-compatible path for the inherited case require a separate reviewed decision if needed. The official H3 optimized-link diagnostic and actual minimum-OS tests remain distinct and not run here.

## Remaining gates

Root build/test still have the inherited HTTP availability failure. Real `MCPInProcess` product construction, session close and reentrancy, real Client/Server session isolation, external product consumer, minimum runtime, H3, security review, independent source review, custody and release remain open. No donor source, frozen reference, root manifest or dependency pin was changed.
