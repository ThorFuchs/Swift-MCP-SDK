# IC06 — Apple public-seam feasibility increment, 2026-12-10

**SOURCE_CANDIDATE / REVIEW_REQUIRED / APPLE_NATIVE_NOT_RUN / RC1 HOLD.**
Base `dca085eb075578bf34c52b1f8c7dbe2003d84168`, tree `c455bea7e815a93c7b292d5bd73cefed28ac4717`. PR #55 Swift-JSON 1.11 activation; no changed portable SDK source, root manifest/lock, frozen reference, product or floor. Existing 20 SDK products remain unchanged. Two separate local public-API host qualification packages; their native resolution must be independently audited on the selected candidate.

## Gates

- AI1: actual AuthenticationServices session with host MainActor window, narrow custom-scheme callback target, single outcome election and structured finite timeout. One active session per agent. Caller cancellation or expiry cancels the owned session; callback and late completion cannot publish twice. Actual start/finish/cancel, registered redirect, signed host and Apple runtime evidence required.
- AI2: actor implementing public TokenStore, exact endpoint-bound versioned bounded record, Security data-protection keychain, non-synchronizable foreground-only device-local accessibility, noninteractive LAContext. Actual signed two-process synthetic write/reopen/replace/isolation/delete probe prepared. No real credentials or writes executed here. One owner per key; cross-owner and cross-process coordination remains host-owned. Keychain operations are synchronous platform calls, not preemptible or a hard timing guarantee. Actual SDK OAuth signOut/refresh races, process restart, locked-item behavior and real device evidence remain required.
- MF1/MF2: separate 27+ static FoundationModels.Tool / @Generable text-only seam witness, explicit known schema and allowlist, finite one-page selection, explicit call, public raw ProviderHandler and RequestContext.budget, native actor/cancellation and joined InProcessSession checks. No generic projection or model session. Full JF5 dependency, MF1/MF2 dynamic fidelity matrix and framework/runtime evidence remain open.
- AI3/AI4 boundary recommendation: the authorization server may federate Apple identity; the SDK remains an MCP OAuth resource client/verifier. An Apple identity token is not an MCP bearer credential. Do not feed one to the resource endpoint or substitute an Apple identity for issuer/resource/scopes/PKCE. Actual broker and optional adapter products stay outside RC1; ratify the identity-boundary decision before freeze. No entitlement or signing changes.

Design choices for independent review: 1–600 seconds for this host browser probe, HTTPS custom-scheme-only scope with exact encoded host/path and no registered query; 256 KiB serialized credential record and 128 KiB logical UTF-8 field allowance, namespace <=128 ASCII bytes, exact HTTPS endpoint <=4096 bytes, 256 scopes. These are probe policies, not a new SDK contract. No user login, Keychain access, live model call, platform floor or publication authorized.

## Actual local isolated checks

Linux x86_64 Swift 6.2.1, Swift language mode 6. Compiled exact BrowserGate.swift + AuthorizationRecord.swift + Harness.swift with swiftc -swift-version 6 -parse-as-library, then with -O. Both executions exit 0: IC06_ISOLATED_CONTROLS=312 PASS. Total 624 controls. Actual helper checks cover exact redirect shape, refusal, single election, deadline, cancellation, 32 x 16 racing contenders, record roundtrip, endpoint/version/corruption/size/namespace guards. Synthetic data only. No Apple framework, SDK library build or Keychain mutation executed.

| Exact file | Git blob | SHA-256 |
|---|---|---|
| BrowserGate.swift | c6d3d2242d76a5dba1b89989e0086d3b63820579 | 31714170928e747176f8903029453c1a68e569dfeb461f8b43145e921a48e53d |
| AuthorizationRecord.swift | 5e39463729c501e4e999aa091ef45a8de3cf9522 | e75978d42634dea2dbc05a12d8b4136e31116cba97ea0a66b759c92c91e38840 |
| Harness.swift | 92af6f849ae3cdd39b8b531e03daf2e9a9614df7 | 14f01a3b0bd13b4caf6a051bf809e8e4de8f1c6e39e587f18e6575d9040b3479 |

The remote blob identities equal the locally compiled bytes. Reproduction commands in AppleAuthorizationConsumer/README.md. Actual native sources and the static MF program are NOT_RUN.

## Upstream and platform authority

Published Swift-JSON 1.11.0 at 0ae4bd6cecc8760c93e21b956847abe547c75cd6 has no JSONFoundationModels product/target. The separate JF candidate at 3f6baad59c1d244e4e9a86a459807d3cafedded2 contains Tools/FoundationModelsSpike/JF2–JF4 but is not a published/admitted bridge. No JF version, fork, local spike dependency or new generic bridge admitted. Preserve ADR 0002/0003 and P04.

Official interface references: [ASWebAuthenticationSession](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession), [presentation context](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationpresentationcontextproviding), [data protection keychain](https://developer.apple.com/documentation/security/ksecusedataprotectionkeychain), [LAContext](https://developer.apple.com/documentation/localauthentication/lacontext/interactionnotallowed), [FoundationModels.Tool](https://developer.apple.com/documentation/foundationmodels/tool), [Generable](https://developer.apple.com/documentation/foundationmodels/generable). Documentation is not compile/link evidence.

Native package resolution, actual Apple API compilation, minimum-runtime and device, signed host, full MF/AI witnesses and independent acceptance remain open. No merge or release action.
