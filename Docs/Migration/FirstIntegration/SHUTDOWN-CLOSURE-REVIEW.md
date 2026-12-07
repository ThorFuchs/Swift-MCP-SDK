# Shutdown and conformance closure — independent process and native witnesses

**Recommendations:** `RECOMMEND_ACCEPT_REQUIRED_PROTOCOL_CONFORMANCE_2026_07_28_SCOPED` for the exact execution source and development host below, subject to independent Control Tower decision. `HOLD_HTTP_SHUTDOWN_ADMISSION`: the original TLS lifecycle `.drainDeadline` failure is retained and its cause is not established; physical reservation bookkeeping is observed indirectly rather than directly instrumented. No merge, release or OAuth scope decision follows from this packet.

## Immutable candidate and independent evidence

| Identity | Commit | Tree |
|---|---|---|
| Production candidate | `dd347169bd96f38efc52521bd45704148d4d8bfd` | `87e60090b8e9864ac5ff59ffbb410b8bc14ee933` |
| Official conformance execution | `4ad459193a23c49481c3b59f0f734ea915041191` | `580a0fedbd6eff92363a5ee6ccf98fd5e9e3b737` |
| Original evidence successor and root build source | `8c8e6ec4d1901f2adf6dbcd6c0ab28bceb57aa63` | `5061003c20687861b2461f064cf12ace2cb5d328` |
| New test/diagnostic and verifier successor | `afdc216952bb9aa9693f17eb625eafff66537436` | `89b252bfcd770b517b93226834fca01fb837d546` |
| Guaranteed HTTPS overlap test successor | `d13872f65b08792301089045b083d0148df0a841` | `848302f8de86d062debc282ec3ccac32ec078de0` |

Git ancestry is candidate → execution → evidence successor → test/verifier successor. Between candidate and execution and between execution and the original evidence successor, changes are documentation only. The later successor adds tests and an independent evidence verifier; production `Sources`, root manifest and lock, official referee/fixture and frozen requirements remain byte-identical to the candidate. Root builds ran at the clean original evidence successor; the final diagnostics ran at the clean test/verifier successor. No complete official conformance run was repeated because no production or conformance-relevant input changed.

The separate Python verifier [verify-shutdown-closure.py](../../../Scripts/verify-shutdown-closure.py) requires Python 3 and PyYAML (host version 6.0.3). It reads three private archives without extraction, recomputes their hashes, derives classifications independently from raw checks, matches every scenario by exact identity against the frozen requirements, compares the sanitized matrix, verifies all 11 subprocess exit codes and both shutdown receipts per profile, and checks the original RED and all 18 GREEN test identities. It emits only sanitized counts and hashes. The Python process is separate from the JavaScript conformance runner; it is not itself an independent Control Tower reviewer.

```sh
python3 -B Scripts/verify-shutdown-closure.py --archive-dir /Users/thorfuchs/Projects/Swift-MCP-SDK/.integration-private-20261206
```

Verifier SHA-256 `d3fe351053610b4ca47f8bb8fcc069f3f75ced2ea4e3845980bff6a98a12d9ea`; sanitized output SHA-256 `d34c338b524bf60ba09fe87e47649c750cb62f48cbddb68276cc3e7bb97e70de`. A modified archive copy was rejected with no standard output. Archive identities independently recomputed:

| Original private archive | SHA-256 |
|---|---|
| `shutdown-conformance-full-debug-4ad4591.tar.gz` | `4182051a38cf70fb83a9e59e76df1b958b8f16d3e9549451bcdf97cb5e2e42a1` |
| `shutdown-conformance-full-release-4ad4591.tar.gz` | `f635b9da7826bc976c00ef53849ac4c5a036864394c4044c6f9f68578154369e` |
| `http-shutdown-candidate-20261207.tar.gz` | `4b1c86b55019433c60d69f24dd72316ac3365f7b2bac558a15a945dd42b49609` |

Debug and Release each contain all 89 official scenarios and seven separate successful Skills diagnostics. The 69 required scenarios have no failures; Debug retains one server SHOULD warning, and both configurations retain two skipped legacy client-header subchecks. Each has 13 successful optional scenarios, six optional OAuth failures and the upstream-skipped Tasks scenario. Both original runner sessions reported `HOLD / exit 1`; the archives independently record HOLD, while their wrapper log does **not** separately persist the outer process exit code. The verifier does not claim independent archival proof of that outer exit code. All 22 recorded inner process exits and all four fixture shutdown/zero-activity receipts were independently verified. Original RED failure and all 18 original GREEN test names and total are verified. No raw OAuth context is published.

## Shutdown findings

| Finding | Disposition | Evidence and limits |
|---|---|---|
| SD-F01 — before/during readiness | `PASS_SCOPED / CONTRACT_REVIEW` | Before `run`, `shutdown()` was observed to be a no-op and a later run accepted work; this packet does not invent a pre-run latching contract. A shutdown requested while event-loop creation was held completed normally after the cooperative gate opened and the owned NIOTS loop closed. Shutdown during a blocked readiness callback cancelled it and joined the listener. Parent cancellation during readiness propagated `CancellationError` and shut the owned loop. Readiness callback failure propagated its sentinel and shut the owned loop. |
| SD-F02 — setup/close and reservations | `PARTIAL / REVIEW_REQUIRED` | The existing partial HTTP/TLS-input and one-slot saturation/recovery witnesses passed. New HTTP/TLS tests filled two slots, observed rejection, released one slot, observed a replacement admitted, then joined shutdown with listener closed and zero logical owners. A controlled six-connection HTTP/TLS input/shutdown race closed every peer and returned zero logical owners; observed peer EOF/reset outcomes are retained. The candidate's synchronized stop gate and `closeFuture` removal were inspected. A subsequent test-only pass-through NIO listener handler observed four accepted child channels in each HTTP and HTTPS run, and every observed child `closeFuture` completed successfully; logical owners were zero. The private physical registry count and an exact instruction-level `insert`/`closeAll` interleaving were not directly instrumented: observed channel closure and reacquisition support, but do not by themselves prove, internal dictionary emptiness. |
| SD-F03 — deadline, channel close and run join | `HOLD` | New cooperative tests distinguish a request completing during drain from a deadline-triggered provider cancellation, peer closure and complete `run` join; both passed within their controlled deadlines. **A separate original TLS service-lifecycle case failed once with `.drainDeadline` in the first 28-test combined matrix.** Its unchanged isolated rerun passed, followed by three passing 28-test combined matrices, five paired-suite runs and three tests that held a separate HTTPS subscription active during the TLS lifecycle; the original failure remains valid, and no causal conclusion is supported. The first failure preceded added test-only failure diagnostics, so no detailed report from that occurrence exists. No timing bound was increased and no failure was masked. There is no absolute termination claim for non-cooperative downstream work. |
| SD-F04 — error, cancellation and ownership | `PASS_SCOPED / RESIDUAL_REVIEW` | The exact readiness sentinel propagated; bind failure left another listener usable; parent cancellation propagated `CancellationError`. Owned NIOTS loops were observed closed via scheduled-task rejection after readiness failure, bind failure, startup shutdown and readiness cancellation. Existing active-provider, pending TLS-verifier, shared-Core and parent-cancellation regressions passed on the clean test successor. The dual operation-plus-event-loop-cleanup failure path was inspected but not fault-injected; abrupt parent cancellation still logs Hummingbird's `CancellationError` and was not suppressed. |

The combined matrix runs independent Swift Testing suites concurrently inside one bounded SDK test command. On the first 28-test run the TLS parameter of `boundReadinessClosesAcceptedSubscriptionChannelsAndListener` threw `.drainDeadline` and the command exited 1; all new `NativeHTTPListenerTests` witnesses passed. The isolated unchanged lifecycle test then exited 0; the same full matrix exited 0 on retry. Two further full matrices with test-only error diagnostics, which rethrow unchanged, exited 0. Another Swift compiler was active on the Mac around the failure; this is context, **not an established cause**. The first witness compile included two pre-existing `UnnecessaryEffectMarker` warnings in `MCPClientAuthorizationTests/OAuthClientTests.swift`; their full output is retained.

### Targeted overlap follow-up

Five sequential repetitions selected the two suites involved in the original failure; all passed. Their timestamps show that the separate HTTPS listener did not become active until after the TLS lifecycle case completed, so they do **not** prove concurrent HTTPS traffic. The five logs are in private `http-shutdown-paired-retries-20261207-ed4c3d5.tar.gz` (1,462 bytes; SHA-256 `376281554776f2d826b647c2ae29ee35255151594db7f011eec23ce9308dfb87`).

The test-only successor `d13872f65b08792301089045b083d0148df0a841` adds `tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen`: it first observes an actual authenticated HTTPS subscription acknowledgement, keeps that stream live while invoking the original TLS lifecycle test with its unchanged 2-second service deadline, verifies the background stream remains live and then joins it gracefully. The initial execution and two further serial repetitions all passed. The first execution used the identical uncommitted test file later committed as `d13872f`; the two subsequent runs used that clean commit. Their private archive `http-shutdown-proven-overlap-20261207-d13872f.tar.gz` is 1,016 bytes, SHA-256 `e2b0c376d233eca873652881542ba50d300148cde05c30c457fdc4fa339c129a`. This is a controlled overlapping case, not a reconstruction of every original concurrent request, scheduling decision or host condition. The original `.drainDeadline` cause remains undetermined.

### Wave 1 physical-channel follow-up

Test-only commit `da7f12b6bb3d25feec4d99ba0de36bbefa56dea9`, tree `abcfdcad879a0793a5ca39bc6b6082b1ae1cf5f7`, adds an inbound pass-through observer on the listener pipeline. The targeted test passed both HTTP and HTTPS parameters; each recorded four accepted child channels, four successful child close futures, zero close errors and zero logical connections after saturation, recovery and joined shutdown. The first targeted execution used identical test bytes before the commit. The expanded native matrix ran against that commit with unrelated documentation edits present: **30 tests in two suites passed**, including the directly observed channels and a real overlapping HTTPS subscription. Neither result proves the private reservation map empty or resolves the earlier `.drainDeadline` cause; SD-F02 remains partial and SD-F03 remains held.

The independent original-archive verifier was rerun and produced the same sanitized output SHA-256 `d34c338b524bf60ba09fe87e47649c750cb62f48cbddb68276cc3e7bb97e70de`. The new private archive `wave1-physical-channel-and-matrix-20261207-da7f12b.tar.gz` is 3,782 bytes, SHA-256 `455cd7a503ba54a6ce39c74abc9918c80f0667987ed32e995866b52d1ad8a008`; every member was compared to its source. It contains the two new test logs, sanitized independent receipt and a manifest. The prior failure and all earlier archives remain untouched. All 27 locked root checkouts were independently checked for exact revision and cleanliness after this follow-up.

## Integrated builds and raw receipt

Both root builds passed at the clean `8c8e6ec4d1901f2adf6dbcd6c0ab28bceb57aa63` source on macOS 27.3 (26C5035r), arm64, Apple Swift 6.4.2; a 4-GiB storage guard protected caches and other processes were not terminated:

```sh
swift build --disable-automatic-resolution --jobs 2 -c debug
swift build --disable-automatic-resolution --jobs 2 -c release
```

The initial 27-test native lifecycle matrix passed on test successor `82b599863a011519749fcc1f30d32502023493f3`. The final 28-test command and all repetitions are preserved exactly in the private logs. They cover the ten additional witnesses and the original 18 native lifecycle/HTTP/NIOTS tests; parameterized HTTP/TLS cases are retained. The 27 locked root checkouts were clean and exact after the runs. macOS NIOTS evidence does not establish iOS-device behavior.

The private closure archive `http-shutdown-closure-20261207-afdc216-r1.tar.gz` is 14,106 bytes, SHA-256 `61f7e8bceb838ef2ec6bf1d847d5e47f1740c7305cdb460e69b5df5545e704ad`; all 18 members were rehashed against their source files. It contains root build logs, all individual test attempts, the failing and subsequent passing matrices, independent receipt, negative control, exact verifier and per-file hashes. The first archive attempt omitted the verifier because a relative `tar -C` path was wrong and exited nonzero; its incomplete archive remains separate, 10,846 bytes, SHA-256 `ea6a78a68650fd9462338adbeb6a89f3c5d6d751b79f903d9c1bc82f44b521d0`. No evidence was overwritten.

## Review request and remaining gates

Request Control Tower acceptance of the required wire-role evidence only for the exact tested source and host, with original HOLD/Exit 1, warnings, skips and optional failures preserved. Do **not** admit the HTTP shutdown candidate until the intermittent `.drainDeadline` is investigated or explicitly dispositioned, and the scoped evidence/limitations for physical reservation release and pre-run shutdown semantics are reviewed. Next dependency-ready work is a controlled reproduction of the TLS lifecycle timeout using the retained test-only diagnostics and an assessment of the existing 2-second contract, without widening the deadline or changing production absent a demonstrated defect.

Actual macOS 15, iOS device and Linux runtimes, physical writer suspension, full optional Tasks/OAuth, dependency/security/license, API freeze, merge and release admission remain separate. OAuth A6 is deferred beyond RC1 by [Issue #23](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23); its future implementation and admission remain separate.
