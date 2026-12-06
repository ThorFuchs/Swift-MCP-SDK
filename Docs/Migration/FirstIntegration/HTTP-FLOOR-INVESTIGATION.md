# S04/S02 HTTP floor compatibility investigation

**Status: TYPECHECK FEASIBILITY ONLY; backend and public TLS compatibility decision open.** SDK source baseline `0aabf660515024959b22e03dcf5ee49b3451d8e1`, tree `f473903b62cd89c88ac1ea3344e692a7ce4b166d`. The inherited HTTP donor is `2cbedd510b15f510c24373ea45ca4fc9cf754cbe`; the SDK development backend pin is `0b8f1691b83a6cedbe1c15096e6b8d7f485d59a9`. This work changes no donor, package manifest, pin, platform floor or production API.

## Official server versions

A read-only upstream tag query on 2026-12-06 returned the following exact commits. In each, the server, configuration and TLS credential declarations examined carry the stated `anyAppleOS` availability. The 0.1–0.5 source objects were inspected locally and the 0.6 source files were read at the exact remote commit. This does not evaluate arbitrary earlier commits or other servers.

| Official tag | Commit | Relevant declaration availability |
|---|---|---|
| 0.1.0 | `c571f7635f63ca6c9f5a1d682d5757c980c246d6` | 26.0 |
| 0.2.0 | `9b75bce220c97a2078eda303f6c11de376a29755` | 26.0 |
| 0.3.0 | `cc494f5ceebd06727c6e250bb502c405f912836b` | 26.0 |
| 0.4.0 | `d2a4723d47fc2d867f1ce0b9726d0c00548bb85d` | 27.0 |
| 0.5.0 | `3e50d9404eb916cd6d030b81af90fdaec73efebc` | 27.0 |
| 0.6.0 | [`05e8e27c0baadad1f9e7740abf321bbbf806dbad`](https://github.com/swift-server/swift-http-server/commit/05e8e27c0baadad1f9e7740abf321bbbf806dbad) | 27.0 |

0.6's manifest still lists macOS 15/iOS 18, but its API annotations are more restrictive. Its server, configuration and TLS credential source blobs are respectively `15acfc05bdd7e5c0127f52f03cc7ac9ad10d6efb`, `9b281c847d7e10ef4d56f641c0bfa3aa6c629e90`, and `6343fa940e217d8cd8c371d6b89741d1a1b56553`. Upstream's [availability change](https://github.com/swift-server/swift-http-server/commit/ae765a35e256bdd04537f901ef8433bf82b55b48) describes the HTTP API/collections/async dependencies behind the 27.0 annotations. Tag inspection neither approves a downgrade nor changes the separate official H3 optimized-link HOLD.

## Actual macOS 15 typecheck controls

On arm64 macOS 27.3 with Apple Swift 6.4.2 and Xcode 27.2 / macOS SDK 27.2, `swiftc -target arm64-apple-macosx15.0 -typecheck` used the existing root Debug modules and the checkout C module maps. The four exact [probe sources](../../../Tools/IntegrationChecks/HTTPFloorProbe/) are deliberately outside the SDK package targets.

| Named input | Exit | Observation |
|---|---:|---|
| `nio.swift` | 0 | Selected `NIOPosix.ServerBootstrap.bind`, `NIOHTTP1` server pipeline and request-part types typecheck at the macOS 15 target. |
| `tls.swift` | 0 | Selected `NIOSSL` server TLS configuration, context and handler construction typecheck at that target. |
| `httpserver.swift` | 1 | The existing `NIOHTTPServer` and configuration/TLS types report macOS 27 availability errors. |
| `httpapis.swift` | 1 | The pinned `HTTPAPIs.HTTPServerRequestHandler` reports macOS 26 availability, and `HTTPTransport` conforms to it. Replacing the listener alone would not eliminate this second floor. |

The positive controls emitted no diagnostics in the final attempt. These are typechecks against already-built modules, not a build of a replacement backend, link, listener, TLS handshake, iOS witness or macOS 15 runtime. The module build freshness is not independently proven by the typecheck; the reproducible runner records module hashes but does not confer source provenance. The corresponding existing checkouts are SwiftNIO `b003027fc38b649a43e9aad77c3d4e4a2c5b6997` (2.105.2), NIOSSL `15e0b9e495786807272dd4891fa4bac76aa43034` (2.37.6), and HTTP API proposal `638af2b908d8109857389689d361e1f45f6617ea` (0.2.0). All 28 root checkout revisions matched the unchanged lock and had no tracked changes after the controls.

The first two attempts failed at setup due to missing C module maps; a third produced the expected results with a harmless test-source warning. They remain separate from the final clean controls. The final `httpserver` stderr was 1,819 bytes, SHA-256 `b12979c7d367d392a779d6c3d6373c490b4459e7c51192d2f079733b2089e7ae`; the `httpapis` stderr was 404 bytes, SHA-256 `8f9a79635209902106e8fec11a54d5be7c8541f1d930f416c83ae666765bfc69`. The two final positive stderr files were empty. Raw local attempts are retained privately. The runner requires an already built root Debug module set, creates only a new operator-specified output directory and performs no build, dependency resolution, network call or cleanup:

```sh
bash Tools/IntegrationChecks/HTTPFloorProbe/run.sh /private/tmp/new-http-floor-control
```

The checked-in runner was executed at SDK source `0aabf660515024959b22e03dcf5ee49b3451d8e1`: its exits were `nio=0`, `tls=0`, `httpserver=1`, `httpapis=1`, with the expected two availability diagnostics and identical before/after tracked-source, lock, selected-checkout and module snapshots. Positive stderr was empty. Runner `httpserver.stderr` was 2,020 bytes, SHA-256 `084efd8bb895bbf55173490d6526ff3d57b0415529c2f92602076b0bfa9c0b98`; `httpapis.stderr` was 473 bytes, SHA-256 `9860543fe189f82007d03208232696f72bce5a33848544aae416c90361505104`. Its integrity snapshot was SHA-256 `6bffbb2a22a13b784aee0b884354ef203c135dc52dabe3528b3515be98bb3947`. A negative control reused the existing output path; the runner exited 2 before writing and the original `exits.tsv` remained unchanged.

After strengthening snapshot failure handling and hashing tracked diffs and probe inputs, an intermediate runner (`run.sh` SHA-256 `85de6a789a60ff4937b25ec899278ca340082b65a50c71e62d9ea835d2ab128f`) was rerun with the same four exits and no positive-control diagnostics. Its before/after integrity files matched, SHA-256 `a580507e1ebfe014c037c1e3457595ed17f4338c1961aaaf35fc737e24c8a728`; the two negative diagnostic hashes and sizes were unchanged from the prior runner invocation. At that run the existing in-process handoff document was modified and the new documentation/probe files were untracked; the code, manifest and lock remained at the stated baseline, and the runner separately hashed its four untracked source inputs and script. Earlier runner outputs and the existing-output refusal were retained.

The finalized runner additionally fails closed if environment identity collection fails. Its `run.sh` SHA-256 is `21fbc377c51b758e0976113b7131bccdffe3f42e24e5235ec84387adf744e9da`; a fresh run produced the same four exits and diagnostic hashes, with matching before/after snapshot SHA-256 `d78c35907be43adcde162a35d8d70ba2abee3011426a7b2406c9de2a94b63bd6`. The tracked handoff document was modified and the new documentation/probe files were untracked during this run. The snapshot hashes the probe files, tracked Git diffs, lock and selected compiled modules, but does not independently hash every generated C module map or establish how the compiled modules were produced.

A successful runner exit means only that the expected typecheck controls and before/after local integrity snapshots matched. Review its individual exits, warnings, SDK, module hashes and checkout identities; absence of a witness remains HOLD.

## Candidate boundary and unresolved decisions

A lower-level SwiftNIO HTTP/1 + NIOSSL adapter is a plausible **investigation candidate**, not an admitted backend. Its minimum graph, official versions, mobile isolation and actual build/link/runtime remain unverified. It would have to replace the current `NIOHTTPServer` listener, consuming reader/sender and `HTTPAPIs` handler seams, while preserving the existing Core dispatcher, HTTP admission, limits, authorization, origin/authority checks, bounded mailbox, writer deadlines, cancellation and join ownership. Merely adding the already transitive `NIOSSL` to the root manifest is a dependency-graph change that requires review.

`HTTPTransport.Security.protectedResource` publicly names the backend's opaque TLS credentials. Tests and the HTTP example construct `.x509(.pemBytes(...))`; the credential and X.509 backing values are not publicly readable. A general conversion of existing values into a different backend cannot be assumed. The maintainer and owner must review whether an SDK-owned TLS input can coexist with the inherited case without an unapproved source/API break, including certificates, key material, reloaders, mutual TLS if applicable, secret lifetime and a migration/versioning policy. No lower-floor backend, fallback or public contract change is selected here.

Any candidate needs test-first real TLS/authorization and loopback witnesses, malformed/bounded headers and bodies, FIN/RST and disconnect, slow write, deadline and cancellation/join, exact Core routing, Linux, mobile foreground lifecycle and actual minimum-runtime tests. H3 concerns the official backend's optimized link and is not closed by a lower-level typecheck. RC1, U00-B, H4/H5, official graph and all platform gates remain open.
