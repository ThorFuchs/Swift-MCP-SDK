# HTTP listener shutdown — candidate for independent review

**Disposition: RED_CONFIRMED → PASS_SCOPED / CONTROL_TOWER_REVIEW_PENDING.** This is a development candidate, not platform, conformance or release admission. OAuth scope remains undecided.

## Exact source and behavior

Base `c15a02260410e9403d53ea57c6ae51d0fc506fe0`, tree `4364202b1a83bf4563ca24e61c913cc2c79d7955`. Test/injection RED `834125f8728ec9c07b2ed7743c47fbc0505dcdc3`, tree `ba7dad70848d02dcab98da0036d5b92bde9a09f2`. Candidate `dd347169bd96f38efc52521bd45704148d4d8bfd`, tree `87e60090b8e9864ac5ff59ffbb410b8bc14ee933`.

The original shutdown races listener and stop tasks, then cancels the listener task. Hummingbird 2.29.0 catches the resulting accept-loop `CancellationError` and logs it at error level. The RED test injects a private test logger into the real listener, confirms that startup is actually logged, then rejects **any** error-level log after orderly empty-listener shutdown. It failed on both the specific cancellation message and the general error assertion. The injection changes no public signature, filtering or normal logging; the only manifest change is a test-target edge to the already pinned `swift-log` product.

The candidate preserves the existing subscription stop and drain phase. It tracks accepted HTTP/TLS channels from synchronous channel setup with a capacity-limited registry and a stop gate. After active requests drain or the existing drain deadline expires, it signals each connection's separately owned stop watcher, closes the tracked channels and calls Hummingbird's actual `shutdownGracefully()` through a private typed adapter. Each connection's structured task group joins its handler; this preserves cancellation of a verifier that has not yet become a registered request owner. It neither edits Hummingbird nor filters its errors. The pre-handler admission gate may reject a channel earlier than the previous handler-level limit; the existing real listener ceiling-and-recovery test passes. This is a behavior change that warrants independent review, including registration/stop races and resource bounds.

The drain deadline bounds when forced channel closure is initiated; it is **not proof of an absolute bound** on all downstream channel close, Hummingbird quiescence or a non-cooperative task. Hummingbird's `shutdownGracefully` waits on NIO's non-cancellable `EventLoopFuture.get()`. Further adversarial shutdown and physical writer-suspension qualification remain open.

## Executed evidence

On macOS 27.3 (26C5035r), arm64, Apple Swift 6.4.2, the RED command exited 1 for the described assertions:

```sh
swift test --disable-automatic-resolution --jobs 2 --filter 'nativeHTTPRegularShutdownDoesNotLogAcceptCancellation'
```

On the exact candidate the following command exited 0 with **18 tests in two suites passed**, including both parameter values in the HTTP/TLS partial-input and lifecycle cases:

```sh
swift test --disable-automatic-resolution --jobs 2 --filter 'nativeHTTPRegularShutdownDoesNotLogAcceptCancellation|nativeHTTPShutdownWithPartialInputIsBounded|nativeHTTPRepeatedShutdownClosesIdleKeepAliveConnections|nativeHTTPShutdownCancelsProviderAndClosesAcceptedSocket|nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose|nativeTLSShutdownCancelsPendingVerifierAndJoinsConnection|nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals|nativeHTTPConnectionCeilingRejectsOvershootAndRecovers|nativeHTTPPeerDisconnectCancelsWithoutProviderCompletion|nativeHTTPParentTaskCancellationJoinsProviderAndSocket|nativeHTTPBindFailurePreservesExistingListener|nativeHTTPShutdownClosesOnlyOwnedSubscriptionsOnSharedCore|nativeHTTPBufferedPipelineDoesNotSignalPeerClosure|nativeHTTPRepeatedFINReleasesOwnersAndRecovers|boundReadinessClosesAcceptedSubscriptionChannelsAndListener|embeddedCancellationJoinsListenerAndCooperativeActiveProvider|ownedNIOTSListenerServesHTTPAndTLSAndJoins|nativeHTTPSSEQuietStreamDisconnectCancelsSubscription'
```

The NIOTS test uses an explicitly owned group on macOS; it is not iOS-device evidence. Parent-task cancellation (as opposed to orderly shutdown) still emitted the Hummingbird `CancellationError` in two passing cancellation tests. The pending-verifier test recorded curl exit 52, an empty reply following intentional connection closure, while its verifier cancellation and deadlines passed. These diagnostics are preserved rather than hidden.

The first typed graceful-shutdown attempt did not compile against the existential `Service`, followed by an ambiguous type-name compile failure. After type erasure was corrected, the empty-listener test passed but the simple graceful-only approach failed the active provider and TLS verifier cancellation regressions. A subsequent channel-close-only attempt still failed the verifier case. A shared stop-stream attempt affected another HTTPS connection because one waiter's cancellation ended the shared stream. Those were transient, uncommitted diagnostics; the exact intermediate trees were not recorded. The final candidate instead uses an independent stop stream per connection and passes the same tests. None of these failures is reclassified as a pass.

Private raw archive `http-shutdown-candidate-20261207.tar.gz`: 8,387 bytes, SHA-256 `4b1c86b55019433c60d69f24dd72316ac3365f7b2bac558a15a945dd42b49609`. It contains the RED, all seven diagnostic logs, the final qualification log and a 27-pin checkout receipt. All 27 locked root checkouts matched their revisions with clean tracked worktrees. Root and fixture lockfile SHA-256 are respectively `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16` and `d6e147e44e768e23e2e233ee1dcd3516007b2404b3c6b7d229c29d2f03b773ad`.

## Official conformance smoke on the documentation successor

`Scripts/conformance.sh smoke debug` exited 0 on clean successor `7aec03599c5dea563a5ae2cc54909325b1f205f6`, tree `0f25159898b6760b638746015ef3271302ed76a6`, whose production and test files match the candidate above. The pinned referee's server `server-stateless` smoke reported 29 successful checks and one retained SHOULD warning; client `tools_call` reported two successful checks. The server fixture exited zero with both services joined and zero activity. This is a **smoke only**, not the complete 69-scenario Debug/Release qualification or an admission decision.

Private complete smoke evidence `http-shutdown-conformance-smoke-20261207.tar.gz`: 21,766 bytes, SHA-256 `50a42360d0973e64859e6d396586cae6d5910788567bc7511f08eb5cf55d657e`. The raw fixture/referee outputs remain private.

## Required review and remaining gates

Request independent Control Tower review of channel setup/admission accounting, per-connection cancellation ownership, the drain/forced-close/quiescence race, error propagation, retained cancellation logs and the lack of a hard bound on non-cooperative downstream work. The accepted required-conformance result remains tied to its original execution source `c942c5cf61b39637dde8f78947ef2756ec15190a`; this candidate changes the production HTTP lifecycle and therefore requires exact-candidate conformance requalification. Full Debug/Release conformance, Release build, Linux, actual macOS 15 and iOS device/runtime, physical writer suspension, dependency/security and release admission were not run or granted in this packet. No official suite or frozen requirements changed.
