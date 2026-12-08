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
