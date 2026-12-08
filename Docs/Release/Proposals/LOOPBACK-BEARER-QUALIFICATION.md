# W1.2 / S08-T03 — loopback bearer (Issue #28)

Status: PREPARED_NOT_RUN / REVIEW_REQUIRED. Base `a4ebc93a53e6491ec6587d7f6352d5bee04cbbb9`; separate task branch,
no change to draft integration PR #22, dependencies or frozen authority.
Maintainer requested the consumer-driven local IPC mode before final RC1 qualification.

Production: literal-loopback-only Security case; plain child channel; shared
method/supplemental/scope access-policy routing; shared bounded Bearer parser
extracted verbatim from OAuth middleware; new mode preflight; TLS metadata
routing unchanged. Host-owned verification and revocation; no OAuth relaxation.
New public parser is intentionally small to avoid duplicated grammar in host
policies. It parses only and must not be used as evidence of token validity.

Tests authored in MCPHTTPClientTests: forbidden binds, exact syntax and boundary,
actual HTTP denial/challenge, authority checks before verifier, scope-filtered
catalog, provider principal, method/scope denial, host revocation, exact endpoint
authorizer with redirects disabled, actual IPv4/IPv6 same-port dual listener
and independent joined shutdown; an explicit two-principal subscription
revocation test requires both acknowledged streams, reader closure, surviving
writer event, rejected revoked request and joined shutdown. Synthetic fixture
tokens only. Tests have not been built or run. Supplemental extension dispatch,
client redirect-negative witness, macOS sandbox consumer and full exact-source
Debug/Release + conformance qualification remain explicit open witnesses.
Retain existing TLS/anonymous tests and AuthorizationStatusTests.

Required next execution on authorized native host: source/graph/lock checks,
`swift test --disable-automatic-resolution --jobs 2 --no-parallel -c debug --filter 'LoopbackProtectedCases|AuthorizationStatusTests|malformedBearerRequestReturns400BeforeVerifier|duplicateCredentialsNeverSelectAWinningToken|nativeTLSAuthorizationChallengesScopesAndCredentialRedaction'`
(adjust filter to match actual test inventory; verify named receipts). Then focused
Release, existing HTTP/client authorization regressions and full conformance on
the eventual integrated source. No workflow activation or hosted spend implied.

## Static fixture review

The initial unexecuted candidate `37f26dd362845051b5af10cb545ae3b6c9848830` passed source readback but
declared a noncopyable `Synchronization.Mutex<Int>` as an ordinary function
parameter. A reduced compiler probe on analysis Swift 6.2.1 rejected that
declaration (ownership required); a Sendable reference owning the Mutex and
captured across a task group typechecked with Swift 6 language mode.
This is a language-mechanism probe, not an actual SDK build or native RED.
The fixture now uses a small Sendable counter reference. No production source
or test assertions changed. Native Swift 6.4.2 build and execution are NOT_RUN.
