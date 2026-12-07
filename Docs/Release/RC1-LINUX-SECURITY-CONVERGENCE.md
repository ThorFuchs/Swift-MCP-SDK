# Wave 1 Linux component and security convergence

Status: `PREPARED_NOT_RUN / REVIEW_REQUIRED`. This is a working disposition for the active Wave 1 queue and does not change any admission. The historical admissions and negative results in the existing ledgers remain in force.

## SQL01 scoped recommendation

Recommend independent scoped admission of the SQLite arithmetic correction and the witnessed tests, limited to SDK `e92185293378b7c853dac843d07b7cf61f49bbb7` on the recorded macOS 27.3 host, and Linux test successor `f8f09b4ff72574ca23560382b40ed9ce4010a866`, tree `f8557213b3f6388de712e030d322315b5163f418`, on the recorded ARM64 Ubuntu guest. Nine tests passed in each Debug and Release configuration on both hosts. The accepted-limit test constructs the store, creates and reloads a record, and closes it; the original abort RED remains valid. Exact raw identities and commands are in [security closure](RC1-SECURITY-CLOSURE.md) and [ARM64 receipt](RC1-LINUX-ARM64-QUALIFICATION-2026-12-07.json). x86_64, combined dependencies and release remain unqualified.

## LNX01: parent selection — eight distinct issues

The retained parent run at `2a6c8f2fc4bedfe0261515e60c4d6f867c7b4dd8` has 75 selected tests and eight issues in four cases. These are observations, not a common-cause diagnosis:

1. `boundReadinessClosesAcceptedSubscriptionChannelsAndListener(tls: true)`: one service `.drainDeadline`; the log records service return after event-loop shutdown. This is separate from the historical macOS SD-F03 failure.
2. `nativeHTTPTaskStatusNotificationsUseOwnedListenStreams`: one missing `resultType:complete` after a cancellation event.
3. `nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals`: two acknowledgement-frame method mismatches, two corresponding empty accepted-task lists, and one `.deadline`. The later test-only CRLF normalization successor `f8f09b4` removes no historical failures; its focused rerun still failed with `.deadline` and did not report the frame assertions.
4. `nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose`: one missing `resultType:complete` following cancellation. Do not assume it shares a cause with the other missing completion.

The exact logs and hashes are in the [ARM64 receipt](RC1-LINUX-ARM64-QUALIFICATION-2026-12-07.json). The parent-only instrumented run reached `first_stop_requested`; this is not attribution for `f8f09b4`. The current test-only successor records a bounded wait's elapsed time, process-running state, stdout EOF, subscriptions, logical requests and connections when the stop wait completes or throws. It preserves the same 15-second deadline and original error. It is **not yet compiled or executed**, and it does not by itself prove actual child exit time, pipe lifetime, channel closure or the cause of the earlier failure. No raw bearer tokens are logged by this instrumentation.

## Distribution decision boundary

The supported contract requires official, version-based dependencies. Prefer an official NIOSSL release only after checking that its vendored code includes the relevant fix and qualifying the graph. The 2026-12-07 source check of 2.37.8 did not establish that fix; see [security closure](RC1-SECURITY-CLOSURE.md). If timely official remediation is unavailable, the alternative for explicit maintainer decision is a versioned, maintained source distribution carrying the exact official fix, one canonical SwiftPM package identity satisfying all incoming constraints, reproducible public-consumer resolution, provenance and notices, and a documented transition back to an official release. That alternative would be an exception to the current official-dependency contract; neither a local checkout nor a mirror proves its distribution. No fork or package-distribution change is authorized by this document.

The separately vendored Swift Crypto BoringSSL and CVE-2026-121482 remain independent review obligations. The proposed combined graph has no admitted distribution identity yet: preserve the SQLite source correction, separately evaluate Crypto 5.1.2 and NIO Extras 1.35.4, and do not claim a combined pass from component results. The exact combined pins, SBOM, notices, external consumer, native platform and full conformance evidence must be generated on an eventual reviewable candidate.

## Crypto advisory scope

The 2026-12-07 upstream advisories identify 5.1.2 as the first patched version for [X25519 low-order input](https://github.com/apple/swift-crypto/security/advisories/GHSA-rch3-xxjq-365j) and [Scrypt memory limits](https://github.com/apple/swift-crypto/security/advisories/GHSA-c24m-vphm-p22w); the isolated ARM64 API probe exercised both rejection paths on Crypto revision `3280a5f72874d2f73bf25551bbb64f524c76d834`. The [VOPRF input-length advisory](https://github.com/apple/swift-crypto/security/advisories/GHSA-jwv7-rv4f-rff2) identifies 5.0.3 as patched. Its fix `c2cbadd7263439d8015189668f96ff5b5be565ce` is an ancestor of that clean 5.1.2 checkout; the probe did not call VOPRF. Prior searches found no direct or searched transitive SDK call site, a bounded observation rather than proof of whole-program or downstream-host unreachability. SDK regression execution, the separate vendored BoringSSL review, and final dependency/security admission remain open.

## NIOSSL targeted regression mapping

The retained [official BoringSSL fix](https://boringssl.googlesource.com/boringssl/+/9b639f5b3b086508c03f6a4a1792e4a6043777ac) changes `X509Test.CRLScopeNameRelativeToCRLIssuer`: three prior success expectations become `X509_V_ERR_DIFFERENT_CRL_SCOPE` for relative/relative, relative/full and full/relative distribution-point combinations. The upstream `x509_test.cc` harness is absent from the vendored NIOSSL tests, so the 181 broad NIOSSL tests do not establish this regression. The mapped production patch removes the relative-name matching path in the prefixed downstream BoringSSL source. A bounded downstream witness needs controlled CA, leaf and CRL fixtures, CRL checking enabled, all three relative-name negative cases and a full-name positive control, with trust verification left enabled. Mapping and execution remain `PREPARED_NOT_RUN`; API availability, symbol prefix and namespace, fixture provenance and both platform results must be verified before claiming closure.
