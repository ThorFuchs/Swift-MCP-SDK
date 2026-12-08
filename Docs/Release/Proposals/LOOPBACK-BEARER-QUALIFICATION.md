# W1.2 / S08-T03 — loopback bearer (Issue #28)

Status: NATIVE_X86_64_DEBUG_RELEASE_ACCEPTED_SCOPED / MACOS_CONSUMER_CLOSURE_ACTIVE. Base `a4ebc93a53e6491ec6587d7f6352d5bee04cbbb9`; separate task branch,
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

## Run 001 — native x86_64 Debug compile RED

Operator-reported exact SDK `181a2dfaddecfe9e28b87be6681c2e6243123040`, tree
`5de647c9ade08705f364925f525ae23f324c8a3c`, unchanged 27-pin lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Ubuntu 24.04.5 / Swift 6.4.2 / native x86_64. Resolve and graph-before
completed exit 0 / JOINED. Final summary HOLD; both 27-pin graph/workspace/
lock/clean-checkout audits MATCH. Test command exited 1 / completed /
JOINED after 383.096340682 s; minimum sampled free 17418039296 bytes;
not a disk-guard failure. SwiftCompile failed in the new
LoopbackProtectedTests.swift. The visible expansion at line 373 contains
`Testing.__checkValue(try await client.callTool("read").text == "reader",...)`
and reports "errors thrown from here are not handled". No test run or named
pass was observed. All five functions / ten intended cases are NOT_RUN,
not runtime failures. Reported log hashes:
stdout `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`;
stderr `57a030dbba8abff9415a0abbf389408d2c0764e31809f4bc08c685a923517673`.
Raw files remain operator-owned; Control Tower has not rehashed them.

A reduced analysis-container Swift 6.2.1 compiler control (Swift language
mode 6, `swiftc -swift-version 6 -typecheck`) reproduced the identical
macro expansion error with an async-throws actor method inside nested
async-throws client/listener closures and a loop. A counterpart evaluating
the same throwing call before the #expect macro typechecked exit 0.
This is a reduced compiler mechanism witness, not a 6.4.2 SDK build.

The test-only correction evaluates each of the four positive async
client expressions before its unchanged assertion. The actual calls,
expected values, error propagation, scopes, witnesses and deadlines are
unchanged. No production, manifest or lock change. No native successor
compile or runtime result yet. Reuse completed Run 001 scratch/cache
exclusively at the same detached source path; retain original top-level
receipts and all negative logs, and write fresh Run 002 receipts.

## Run 002 — exact native x86_64 Debug GREEN (2026-12-08)

Operator terminal return: `PASS_SCOPED_PENDING_REVIEW` on SDK
`20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree
`0cdbe7493b7109a34b74b1620e8fe587ccc16301`, unchanged 27-pin lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Ubuntu 24.04.5 / native x86_64 / Swift 6.4.2 release toolchain / Debug.
Network isolation disabled. Exact warm adapter at `2902642fa09ba7f76147938b421d511658a39f3a`,
blob `32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a`.
The four Run 001 stage log pairs were checked by the adapter;
original Run 001 summary SHA-256:
`9226c0a52cc186ab0e660824104222ed11c009055c6fffcb0b8a4549ed9adbcc`.
Both historical and new 27-pin graph/workspace/lock/clean-checkout audits MATCH.
Run 002 checkout, graph-before, test and graph-after all exited 0 /
completed / JOINED. Actual test exit 0. Classifier six synthetic controls
passed; aggregate, one_run and clean true; adverse_test_outcome false.
Five named functions passed (ten intended cases, including six bind parameters):

- rejectsNonLiteralLoopbackBind(_:)
- bearerParserPreservesExistingSyntaxAndBound()
- localBearerAuthenticationScopesRevocationAndPublicClient()
- revocationEndsOnlyTheOwnedSubscription()
- dualLoopbackListenersSharePortAndJoinIndependently()

The source-reviewed assertions cover the reported local bearer and challenge
path, principal/scopes/provider effects, token revocation, per-principal
subscription closure and surviving sibling delivery, two same-port IPv4/IPv6
listeners and joined cleanup. The actual revoked-stream termination variant
is not present in the pasted summary. Build complete 73.62 s (reported
compiler wall time, not runtime duration). Entry free bytes 17417740288.
Prior top-level receipts unchanged; Run 001 remains historical compile HOLD.
Scratch/cache reused as mutable working data. No production change between
Run 001 and 002. Raw Run 002 log hashes, individual named lines and
revocation marker are not yet provided to Control Tower; native return is
operator-reported and adapter-verified, not independently rehashed here.

Recommendation: ACCEPT_SCOPED for these exact native x86_64 Debug
feature witnesses, subject to maintainer review/ratification. Development
consumers may prepare against the immutable candidate; no production
consumer/security/release admission follows. Retain all earlier checkpoints
above as historical. The host policy owns token validity and challenges,
the host client owns endpoint pinning and no-redirect/no-proxy configuration;
there is no generic SDK plaintext-bearer forwarding guarantee.
Release, macOS sandbox and independent consumer qualification, supplemental
authorization route and redirect-negative witness, explicit anonymous
credential-refusal and TLS/OAuth regression, security/API review and final
integrated conformance remain open. No merge or workflow dispatch.

## Run 003 — native Debug regression and offline reconciliation

On the exact same execution source `20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree `0cdbe7493b7109a34b74b1620e8fe587ccc16301`, the
18 selected baseline functions / 25 cases passed in three target-local
Swift Testing runs. The test command exited 0, all three stages completed
and joined, historical pre/post audits MATCH on all 27 pins, and prior
receipts remained unchanged. The original summary remains HOLD because
the original classifier expected one aggregate; the separate, exact-run
reconciler passed after validating all three runner boundaries, named
membership, stage/log SHA-256 anchors and predecessor inventories.
Twelve synthetic controls passed. The native execution and the subsequent
offline reclassification are distinct. See [qualification record](https://github.com/ThorFuchs/Swift-MCP-SDK/commit/8ed6d8d2ef8243f9fcc210e4815f61937a9e3310).
The operator verified raw files in the Codespace; Control Tower did not
independently download/re-hash those raw bytes. Historical audit only
for the offline reconciliation. No new runtime run.

Together Run 002 and Run 003 cover 23 named functions / 35 cases.
Run 002 summary SHA-256 2c3523f86bf9e9269108a80ac351c84552a157f69e8068d1b94ceeccf3956c62;
the recovered revocation marker is
`LOOPBACK_REVOCATION reader=noResponse siblingActive=true`.
The revoked stream ended without a terminal MCP response in this witness;
its sibling remained active. Do not promise graceful terminal delivery
on revocation.

Control Tower review recommendation: ACCEPT_SCOPED for these exact native
x86_64 Debug feature and baseline witnesses, pending explicit maintainer
ratification. No general platform/security/release or integration
admission. Earlier checkpoints in this document remain historical.

## Next bounded consumer-closure increment (planned)

- Keep the execution commit immutable. A revision-pinned development probe
  on macOS may exercise it in an isolated worktree/consumer, not replace
  an admitted product dependency or publish an SDK release.
- On an operator-approved native host, record actual toolchain, architecture,
  capacity, exact source and resolved checkout graph. Qualify the same
  feature and baseline test inventories in optimized Release. Record
  target-local aggregates instead of assuming one runner. Add explicit
  anonymous credential refusal, supplemental authorization dispatch
  (allow and deny) and redirect-negative witnesses on a separate test-only
  successor; do not silently transfer test identity.
- In the actual signed sandbox consumer, prove off by default, both literal
  loopback listeners and joined shutdown, per-client consent and token
  revocation, provider-visible scopes, foreign Host/Origin rejection before
  authentication, no unauthorized bind/forwarding, and unaffected sibling
  principal. Use synthetic data/tokens; no real library contents or private
  signing material in public receipts. Client policy pins the exact endpoint
  and disables redirects/proxy; document noResponse on the revoked stream.
- Independent review and maintainer admission precede product integration.
  Full RC1 conformance and broader security/dependency/platform gates are
  separate. No workflow activation, heavy execution, merge, or tag
  authorized by this plan.

## Maintainer ratification and Wave W1.2 / S08-T03-LB closure (2026-12-08)

The maintainer explicitly accepted the Control Tower recommendation:
`ACCEPT_SCOPED` for exactly 23 native Linux x86_64 Debug test functions /
35 cases from Run 002 and Run 003 on SDK
`20cecb85a0d8e3112e2176a92f8cfaa2366e6eab`, tree
`0cdbe7493b7109a34b74b1620e8fe587ccc16301`, lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
The admission is based on source review and operator-executed, digest-anchored
reconciliation of historical native receipts. Independent raw-file custody
remains outstanding; no new native run or live audit was made during offline
reconciliation. Preserve Run 001 compile RED, capacity HOLD and original
Run 003 classifier HOLD. See exact [tooling receipt](https://github.com/ThorFuchs/Swift-MCP-SDK/commit/8ed6d8d2ef8243f9fcc210e4815f61937a9e3310).

The next bounded wave **Loopback Consumer Closure** is authorized for
preparation, test-only source work, and isolated consumer-probe handoff.
Track A: prove remaining supplemental authorization (allow/deny and provider
effects), explicit anonymous credential refusal, and redirect negative with
the documented pinned local client policy; then exact native Debug and
Release on reviewed source. Track B: private consumer probe on macOS, with
synthetic data, signed sandbox and approved operator capacity. No product
dependency pin change. Classifications CODEX_READY / REVIEW_REQUIRED /
OPERATOR_REQUIRED; protected actions remain separate. Existing global
security/dependency/physical writer/platform/custody and RC1 gates unchanged.
No merge, tag, workflow activation, heavy execution or release authorization.

## Run 004 — exact consumer-closure native Debug GREEN (2026-12-08)

Operator return: `PASS_SCOPED_PENDING_REVIEW` on SDK
`afffa4d49336f72a2742b522d6ef98f88b662010`, tree
`cca4fc56560018d76cad067bfe522b85c10afa61`, unchanged 27-pin lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Native Linux x86_64 / Swift 6.4.2 release toolchain / Debug.
Network isolation false. Exact launcher at `8910251ea7d8bf8791ca4ce170e349f6274d1acc`,
blob `be065bfefc05a75705de11059ead805bcbcf1fc2`.
Twelve synthetic classifier controls passed; historical regression
reconciled before execution. Explicit operator warm Debug 12 GiB entry
policy: 14679801856 available bytes at each reported path at preflight
and immediately before execution. The live guard remained 4294967296 bytes.
Checkout, graph-before, consumer-closure and graph-after all completed
exit 0 / JOINED. Actual test exit 0. Both 27-pin graph/workspace/lock/
clean-checkout audits MATCH. Prior top-level receipts unchanged.

| Target | Functions | Cases | Suites | Aggregate seconds |
|---|---:|---:|---:|---:|
| MCPHTTPTests | 8 | 8 | 1 | 34.155 |
| MCPHTTPClientTests | 12 | 17 | 3 | 44.388 |
| MCPHTTPAuthorizationTests | 6 | 13 | 0 | 0.018 |
| Total | 26 | 38 | 4 | — |

All named outcomes and target-local aggregates matched without a new
offline reconciliation. The original 23-function / 35-case inventory
was rerun on this test-only successor; three new real HTTP witnesses:

- `supplementalAuthorizationRequiresExplicitPermissionAndCatalogScope()`:
  PASS 1.321 s; default and explicit method denial, catalog scope denial,
  verified writer principal and one permitted provider effect.
- `developmentModeRefusesCredentialsBeforeProviderEffects()`:
  PASS 1.341 s; bearer request rejected 403 without effects, positive
  credential-free control permitted.
- `pinnedLocalClientDoesNotFollowRedirectOrForwardBearer()`:
  PASS 0.004 s; actual HTTP 307 on an authorized local request, positive
  reachable second-listener control, no redirected request/credential
  and no MCP response frame. Scope is the endpoint-pinned authorizer with
  dedicated no-redirect/no-proxy client, not a generic SDK guarantee.

The source delta from admitted 20cecb8 contains only the qualification
note and append-only test fixture/import additions. No production,
manifest, lock or old assertion changes. Run 002/003 ACCEPT_SCOPED
remains exact-source historical admission. Run 004 review recommends
ACCEPT_SCOPED for these 26 functions/38 Debug cases on afffa4d, pending
maintainer ratification. These are execution counts, not a claim of
38 new unique requirements. Operator return is launcher-verified;
raw Run 004 stage log hashes, minimum sampled free bytes and summary
SHA-256 have not yet been returned or independently rehashed here.

Next: exact same-candidate optimized Release Run 005, using the
unchanged launcher and historical Debug receipt verification. Its
16 GiB entry floor remains mandatory and its 4 GiB live guard unchanged.
Last reported Run 004 entry capacity was below 16 GiB; actual current
free space must be measured, not inferred. No Release execution or
capacity exception authorized by this record. No arbitrary cleanup.
If capacity is insufficient, select separate authorized capacity or
retain infrastructure HOLD. Signed macOS consumer probe, general
security/API/dependency and H4/platform gates, exact integrated
conformance and RC1 admission remain open. No merge or product pin change.

## Run 005 — exact optimized Release GREEN (2026-12-08)

Operator return: `PASS_SCOPED_PENDING_REVIEW` on SDK
`afffa4d49336f72a2742b522d6ef98f88b662010`, tree
`cca4fc56560018d76cad067bfe522b85c10afa61`, unchanged 27-pin lock
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Native Linux x86_64 / Swift 6.4.2 release toolchain / optimized Release.
Network isolation false. Same launcher `8910251ea7d8bf8791ca4ce170e349f6274d1acc`,
blob `be065bfefc05a75705de11059ead805bcbcf1fc2`.
Twelve synthetic controls passed; historical regression reconciled;
launcher verified the same-candidate Debug prerequisite and its receipt
pairs. Available bytes at all three monitored paths were 18204672000
(approximately 16.95 GiB) at preflight and immediately before execution.
The original 16 GiB entry and 4 GiB live guard remained unchanged.
The previous capacity HOLD is retained. The observed free-space increase
from the failed preflight is 3526983680 bytes; the actual reclaim command,
LNX01 before/after reconciliation output and storage custody receipt were
not included in this return. Do not infer completion of those steps solely
from the increased capacity.

All three stages (graph-before, consumer-closure, graph-after) completed
exit 0 / JOINED. Actual test exit 0. Both 27-pin graph/workspace/lock/
clean-checkout audits MATCH. Prior top-level receipts unchanged within the
loopback launcher's scope, including Run 004.

| Target | Functions | Cases | Debug aggregate seconds | Release aggregate seconds |
|---|---:|---:|---:|---:|
| MCPHTTPTests | 8 | 8 | 34.155 | 3.798 |
| MCPHTTPClientTests | 12 | 17 | 44.388 | 4.461 |
| MCPHTTPAuthorizationTests | 6 | 13 | 0.018 | 0.007 |
| Total | 26 | 38 | 78.561 | 8.266 |

Three added witnesses in Release:
- supplementalAuthorizationRequiresExplicitPermissionAndCatalogScope() PASS 0.139 s.
- developmentModeRefusesCredentialsBeforeProviderEffects() PASS 0.139 s.
- pinnedLocalClientDoesNotFollowRedirectOrForwardBearer() PASS 0.002 s.

The same 26 functions/38 cases passed per configuration: 52 function
executions / 76 case executions across Runs 004 and 005, not 76 distinct
requirements. All target-local aggregates matched without offline repair.
The aggregate timing comparison is descriptive of these single executions;
it excludes compilation and is not a benchmark. No production, manifest or
lock delta between configurations. The earlier exact 35-case Debug
admission remains distinct and historical.

Control Tower review recommendation: ACCEPT_SCOPED for these exact
native Linux x86_64 Debug/Release feature, security-witness and baseline
regression executions, pending explicit maintainer ratification. Operator
return reviewed against pinned launcher and source; raw Run 004/005
summary hashes, stage log digests, minimum sampled free bytes and current
revocation marker variants not independently obtained here. This is not
a fresh live audit by Control Tower. Preserve all prior RED/HOLD records.

Next gate: actual signed macOS sandbox consumer evidence (isolated probe),
then exact consumer scope review and separately authorized integration.
The client policy witness does not guarantee redirect safety for arbitrary
HTTP client configurations. No admission of generic SDK security,
dependency advisories, H4, broad platform coverage, API freeze, final
integrated conformance or RC1 release. No product pin change, merge, CI
dispatch or tag. No further Linux feature additions required for the
currently defined matrix unless review identifies a missing witness.

## Maintainer ratification — native Debug/Release matrix (2026-12-08)

The maintainer accepted proceeding from the Control Tower recommendation:
`ACCEPT_SCOPED` for exactly 26 named functions / 38 cases per configuration
(52 function executions / 76 case executions), native Linux x86_64,
Swift 6.4.2, Debug Run 004 and optimized Release Run 005, on SDK
`afffa4d49336f72a2742b522d6ef98f88b662010`, tree
`cca4fc56560018d76cad067bfe522b85c10afa61`, lock SHA-256
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
The historical 35-case admission on 20cecb8 remains separately recorded.
This closes the selected native x86_64 SDK qualification track only.
Run 004/005 raw archives remain operator-owned; independent raw custody
and the separate LNX01 reclaim before/after receipt remain open.
The operator summaries, reviewed launcher and exact source support the
scoped decision, not a general security/release guarantee. Preserve
all previous RED/HOLD records and unchanged safety guards.

Next active track: isolated, actually signed macOS sandbox consumer
probe with Chat Library. Maintain the existing consumer task handoff;
no product dependency change, app release, main merge, new signing
authority, hosted workflow or heavy native run without separate approval.
An unsigned archive or root SDK test is insufficient for this gate.
General security/dependency/API, H4, broad platform, source custody
and integrated conformance remain separate release prerequisites.
