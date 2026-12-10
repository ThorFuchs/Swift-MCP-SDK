# IC06 AI1/AI2 host feasibility

This separate qualification package uses only the public MCPClientAuthorization product. It is not a new SDK product and introduces no Foundation Models, Security or UI imports into the root package. The local path binds the exact containing SDK checkout; the actual resolver graph and compile/link still require a separately reserved Apple host.

AI1 uses a host-provided MainActor presentation anchor and ASWebAuthenticationSession's custom-scheme callback. The narrow probe accepts HTTPS authorization URLs, a lower-case reverse-DNS custom scheme with no registered query/fragment/userinfo/port, exact encoded host/path, and finite 1–600 second session timeout. It does not own PKCE, state, issuer, scopes, token exchange or Sign in with Apple. It deliberately does not implement universal-link, loopback or a general redirect policy. Callback/cancel/deadline election is independent of browser UI; a late platform callback cannot publish another result. Native start/finish/cancel, real presentation anchor, signed app redirect registration and browser lifecycle remain unexecuted.

AI2 uses Security's data-protection keychain, non-synchronized generic password records and WhenUnlockedThisDeviceOnly accessibility. Host chooses a bounded namespace; exact HTTPS endpoint UTF-8 bytes identify the record (SHA-256 account, exact endpoint checked in the payload). A record binds issuer and resource as data, not a second key or a replacement for the SDK's issuer/resource validation. No access-group, entitlement, system credential or global Keychain change. No interactive authentication request; locked/unavailable/corrupt items fail explicitly. One active OAuthClient per key; no cross-process compare-and-swap promise. A cancelled deletion remains eligible so SDK sign-out cannot skip the final delete. No automatic broad cleanup.

## Local isolated controls

From the SDK root, in a fresh temporary directory:
```bash
P=Tools/Qualification/AppleAuthorizationConsumer
OUT="$(mktemp -d)"
for mode in debug release; do
  opts=()
  if [ "$mode" = release ]; then opts=(-O); fi
  swiftc -swift-version 6 -parse-as-library "${opts[@]}" \
    "$P/Sources/AppleAuthorizationProbe/BrowserGate.swift" \
    "$P/Sources/AppleAuthorizationProbe/AuthorizationRecord.swift" \
    "$P/Harness/Harness.swift" -o "$OUT/$mode"
  "$OUT/$mode"
done
```
Actual Swift 6.2.1 Linux x86_64: 312 controls in each mode. They exercise the exact helper files and synthetic records, not Apple frameworks. See the closure record for hashes.

## Native host handoff (not run)

Use a fresh detached source checkout at the reviewed candidate with exact manifests/locks; reserve the Apple host. Seed and audit the separate package's graph against the selected SDK root lock before building Debug and Release. The actual macOS/iOS 15/18 floors and signed host remain distinct from a modern-SDK compile. Obtain explicit host authorization for Keychain writes and actual browser presentation; do not run against existing accounts. The macOS executable requires a fresh UUID namespace and the literal opt-in flag, and must be run as two separate signed invocations (same executable and namespace):
```
KeychainProbe write <new-UUID> --allow-synthetic-keychain-write
KeychainProbe reopen <same-UUID> --allow-synthetic-keychain-write
```
The second phase checks durable reopen, issuer/resource replacement, exact endpoint and namespace isolation, cancelled delete and scoped cleanup. Record only redacted status, exit, identity, signing/OS and process receipts. A separate `cleanup` invocation can remove those same three synthetic entries if explicitly authorized. A macOS CLI run does not qualify iOS or real browser flow. Actual OAuth signOut/refresh races with this store and real signed host/UI cancellation still need native witnesses; existing SDK owner tests are not transferred. MF1/MF2 retain the separate JF admission dependency.
