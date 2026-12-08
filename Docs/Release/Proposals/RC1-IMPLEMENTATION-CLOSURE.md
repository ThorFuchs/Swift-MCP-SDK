# RC1 implementation versus qualification closure — 2026-12-08

Status: SOURCE_REVIEW / PREPARED_NOT_RUN. Active Wave 1 under #23;
S08-T01–T05, S09-T01–T04, S10. No new roadmap, source/dependency
admission, merge, CI or heavy execution. Exact baseline cd5ee57592d39f86972c7037f5c443206e9f256b, tree
be92625084763c72ac441f68d45e741771af13f7, existing 27-pin lock.
This is the already scoped-admitted loopback evidence successor,
not the in-flight SEC04 graph or a final integrated RC1 tree.
PR #30 LNX01 tooling/test delta remains separate.

## A1–A5 actual implementation audit

| Slice | Source owner / existing tests | Disposition |
|---|---|---|
| A1 | Discovery.swift; RFC 9728 and 8414/OIDC candidates, resource and issuer binding; OAuthClientDiscoveryAndIdentity | IMPLEMENTED; scoped required referee and native consumer evidence; final graph/platform/security review open |
| A2 | Configuration.swift / Flow.swift; preregistration, CIMD, DCR, none/basic/post; same test suite | IMPLEMENTED within current Bearer contract; no A6 grant or private-key flow claim |
| A3 | Flow.swift / Support.swift; PKCE S256, state, redirect, issuer, token type; OAuthClientCodeFlow | IMPLEMENTED; scoped evidence; credential/error and host redirect-policy review remains |
| A4 | OAuthClient.swift / Flow.swift; scopes, bounded step-up/retry, refresh, expiry, offline access; OAuthClientScopesAndRefresh | IMPLEMENTED; scoped evidence; cancellation/concurrency/host contract review |
| A5 | OAuthClient.swift / TokenStore.swift; load/save/delete, sign-out, migration; OAuthClientLifecycle | IMPLEMENTED; in-memory host-store tests, actual durable cross-process host consumer not yet witnessed |

Source comparison from the last accepted required-conformance candidate
07317ee to this base finds no change to MCPClientAuthorization,
MCPHTTPClient or MCPClientAuthorizationTests. The earlier conformance
report lists all 25 required auth/* scenarios SUCCESS in both Debug and
Release (within the 69 required scenarios, not additional). Closure II
on exact 07317ee has accepted required conformance. Its outer runner
HOLD and optional failures/skips remain historical. The public-API
synthetic HTTPS consumer on macOS covers real trust and rejection,
PKCE, step-up, refresh, migration, and host in-memory persistence.
It is not a live real-provider or cross-process Keychain witness.
See RC1-SCOPED-ADMISSION.md and RC1-CONSUMER-EXPANSION.md.

Do not implement A6 or a second OAuth engine. Host owns browser,
token store and user interaction; real provider and process-restart
qualification require appropriate host adapters and approved synthetic
or authorized test accounts. Reconcile earlier ADR aspirations
(e.g. metadata cache and token-store wording) against actual admitted
semantics and frozen obligations before making release promises.
Independent authorization lifecycle, redirect and trust review first,
with targeted private test-first follow-up for any suspected security
defect under the ratified security policy. No public new vulnerability
claim or confidential report content in this record.

## Open Core consumer contracts (reported public issues #66–68)

- #66: existing ServerConfiguration accepts terminalWork 1,000,000;
  RequestBudget.defaultSubsystemLimits numeric allowance is also
  1,000,000 and TerminalResponse.reserve debits its subsystem
  reservation before request work. Source-level hypothesis, not a
  confirmed reproduction here. Test default, 900,000, 1,000,000; accepted
  configuration must serve discovery, or the unusable upper boundary
  must be explicitly rejected. Do not arbitrarily increase work limits.
- #67: current terminal response is single-use; successful result
  encoding failure cannot simply retry the same used account.
  Existing terminalSerializationExhaustionAttemptsNoWrite deliberately
  protects a fail-closed one-attempt invariant. New Core witness uses
  the reported representative shape and exact configuration bounds,
  verifies a correlated response (valid success or bounded request
  error) and a later healthy request on the same Server. A real STDIO
  subprocess follow-up must demonstrate child survival and framing.
  A verified defect needs an explicit bounded error-delivery design;
  do not weaken the existing exhaustion/ownership invariant or turn
  transport faults into success. Actual failure reproduction NOT_RUN.
- #68: MCPProtocol.WireCodec uses .preserved. The locked Swift-JSON
  1.9.0 JSONWriter preserves original lexemes but otherwise renders
  normalized exponent components; inspected Swift-JSON main still
  contains that path. The exact numeric value is preserved but typed
  consumers may reject exponent-spelled integral fields. New witnesses
  inspect parsed originalLexeme for TTL 60000 and SDK-created typed
  integers 10/6080/60000, as well as exact values. Treat raw wire
  interoperability as distinct from mathematical correctness.
  Coordinate owner-local Swift-JSON policy/API review; no donor edit,
  unbounded expansion, blanket rewrite of received lexemes, number
  coercion or unapproved dependency change.

Four test functions / six planned cases in RC1ConsumerContractCases.
All original RuntimeCases unchanged. Native compile/run NOT_RUN.
A green #67 result alone would mean this Core witness did not reproduce
the reported failure; it is not STDIO admission. Report exact named
outcomes and actual command exits; retain RED. If no defect is reproduced
do not modify production code just to obtain a different test result.

## Remaining implementation versus testing

1. Reproduce the three public Core consumer findings. Fix only confirmed
   violations in their owning modules; #67 may require an explicit
   error-reserve/ownership contract decision, #68 a Swift-JSON owner
   decision and versioned consumer qualification.
2. H4: test infrastructure / possible defect fix, not a new HTTP stack.
   Direct accepted-child non-writability overlapping actual suspended
   writer entry, and separate STDIO pipe evidence; bounded joins.
   Preserve existing shutdown residual and accepted lifecycle evidence.
3. Runner: make the existing official conformance orchestration
   platform-capable (host probes/process ownership/raw receipts;
   reuse qualified Linux helpers). No second referee or changes to
   frozen requirements, preserve optional outcomes and outer HOLD.
4. Integration/Shipping Graph, final API/docs/provenance, security
   disposition, custody and exact-tree admission remain release
   work. SEC04 runs independently, not merged here. Actual Linux
   ARM64/x86_64, macOS minimum and iOS/iPadOS device/profile coverage,
   signed Chat Library sandbox, external consumer, all applicable root
   suites, and final official conformance are primarily qualification.
   These can reveal defects; do not assume there will be no further
   implementation work.
5. Full Tasks Extension and A6 remain queued Waves 2/3, not new RC1
   gates. Existing mandatory behavior/safety defects cannot be waived.


## Direct implementation checkpoint — 2026-12-08

The maintainer authorizes direct repository implementation, not a
delegated Codex handoff. Separate exact unchanged-production native
reproduction candidate `e489898d1632a4be8e5e5d55e6363d9ae8cab82c`, tree
`d0391f9ee4735ea0ae185e969e8a5265ae2b2cf2`,
branch `work/rc1-core-consumer-baseline`. Adds the original four
Core consumer witnesses (six cases) and identical real STDIO fixture/
subprocess witness (one case) relative to cd5ee57, plus this original
inventory. No SDK production or dependency delta. Native baseline
execution NOT_RUN; do not describe this as an observed RED.

### #66 — candidate correction

Commit a62ebe82e214a3e76035e0e819062f1c05689e3e adds an internal
terminal-only reservation path. RequestWork and every subsystem
total remain unchanged. Preserve 10% (100,000 units) of the
default numeric cap for the request, equivalent to the numeric
headroom of the previously reported usable 900,000 terminalWork
configuration. The 1,000,000 configuration and public ordinary
reserve API remain accepted. This is a conservative partition,
not a guarantee that every request fits the retained finite limits.
Four direct partition/control cases added. A standalone Linux
Swift 6.2.1 / language mode 6 probe compiled the **exact** new
RequestBudget.swift Git blob 9de296d4de4301149f88711af2607807457762a0
(with verified git hash-object), executed three work values and
the insufficient-headroom rejection; all four controls passed.
Observed numeric remainder 737856 / 100000 / 100000, same aggregate
request work debited, no outstanding reservation, general reservation
unchanged. This is NOT a native SDK 6.4.2 build or discovery witness.

### #67 — bounded pre-delivery recovery

Commits 166fee17831467104da1a5195b8ac0edae707c55,
fc4e1f2ca1b8c3123089b65462b8a48c6b0a5237 and
`44518b64d80f6f082014250471692a96b8448ce1` implement a candidate refinement of the terminal
encoding contract. One primary and at most one independently prepaid
error encoding, only for ordinary result-encoding resource/limit
exhaustion before terminal election or delivery. Partition from the
existing terminal ticket: errorWork = 4096 + fixed transport charge,
only if the primary retains at least 4096 work and all subsystem
partitions remain positive. No replenishment or increased request/
transport budgets. Retain the original request ID, consume permission
before suspension, reject wrong ID, preserve cancellation and
unrecoverable accounting failures. Only generic correlated internal
error is eligible, never a retry of an error or failed sink/write.
Minimum reserve and a fallback that cannot encode remain fail-closed.
This deliberately refines one-encoding-attempt semantics while
preserving one terminal election and one write; review the explicit
design choice and its capacity/regression effects before admission.
The existing HTTP accounting observation and existing
terminalSerializationExhaustionAttemptsNoWrite test are preserved.
Five direct recovery tests plus the real subprocess witness with
the reported configuration and large synthetic result shape.
The subprocess verifies correlation, complete success or bounded
request error, another healthy request and child exit/zero ownership.
No native compile, RED, GREEN or actual child-survival claim.

### #68 — owner-local Swift-JSON proposal

The existing preserved-style contract explicitly falls back to
normalized spelling for constructed numbers with no original lexeme.
Do not globally change that behavior or traverse/normalize all JSON
again in the SDK. Separate [Swift-JSON proposal](https://github.com/ThorFuchs/Swift-JSON/commit/87c130de643f91a720b54c2928399592bcf39d9f),
tree da82bfa18a6a5f97256701e0b6a1b48df7c1b216, branch
work/mcp-plain-constructed-integers, based on reviewed main
614cf2dc3c07ada749004a09ce883ca3c45faa65. Proposed additive
JSONWritingOptions.writesPlainConstructedIntegers defaults false;
preserved writer emits at most 21 decimal digits for a constructed
integral value via the same metered cursor, without dense allocation.
Parsed lexemes, legacy defaults, normalized mode, numericText,
canonical RFC 8785, exact identity and parser remain unchanged.
Three new focused owner tests (legacy/parsed controls, bounded
expansion/output limit, typed encoder). Native qualification and
API review NOT_RUN. No merge, version tag, publication or SDK pin
change. After approved official version and independent graph
resolution, intended SDK WireCodec.write change:
```swift
var options = JSONWritingOptions(limits: limits, numberStyle: .preserved)
options.writesPlainConstructedIntegers = true
return try JSONWriter(options: options).writeWithReport(value)
```
Do not apply this while pinned 1.9.0 lacks the API. Review effect
on all WireCodec consumers and exact parsed request IDs, including
cache TTL, typed tool output, large integers, bounded output and
external typed interoperability. The two #68 SDK witnesses are not
expected GREEN before the dependency and integration decision.

## Exact native handoff

Correction execution candidate `44518b64d80f6f082014250471692a96b8448ce1`, tree
`73ae05627e89fdd15e953121a4c0e576dad1601b`.
Exact recursive tree comparison against baseline finds only:
- Sources/MCPServer/Dispatcher.swift
- Sources/MCPServer/RequestBudget.swift
- Sources/MCPServer/TerminalResponse.swift
- Tests/MCPServerTests/TerminalBudgetPartitionTests.swift
- Tests/MCPServerTests/TerminalRecoveryTests.swift
Dispatcher delta is comment-only. Baseline public witnesses and STDIO
fixture/test blobs are identical in both candidates. All active
manifests, locks, frozen protocol/referee inputs and other sources
unchanged. Root lock SHA-256
2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16.
No dependency or production integration onto PR #22 yet.

Run baseline first on an approved exclusive native 6.4.2 host.
Root focused filter:
```text
acceptedTerminalWorkCanServeDiscovery|largeValidProviderResultDoesNotPoisonServerSession|discoverTTLUsesInteroperableIntegerLexeme|typedIntegralToolOutputUsesInteroperableIntegerLexemes
```
Capture actual named outcomes and exits; compile/harness failures
are not defect reproduction. Then correction focused filter:
```text
acceptedTerminalWorkCanServeDiscovery|largeValidProviderResultDoesNotPoisonServerSession|terminalReserveKeepsIndependentNumericHeadroom|terminalPartitionRejectsInsufficientNumericHeadroomBeforeReservation|TerminalRecoveryCases|terminalSerializationExhaustionAttemptsNoWrite|HTTPResponseCopiesRemainInTheOriginalTerminalReserve
```
This selection intends 11 named functions / 15 cases (two public
Core functions/four cases, two partition functions/four cases, five
recovery functions/five cases, two retained controls/two cases:
total 11 functions/15 cases). Verify actual tool
selection and named outcomes. Execute real
boundedProviderResultLeavesRealStdioChildUsable separately against
the respective exact StdioFixture binary (including independently
resolved/audited fixture graph; existing 13-pin fixture has two
historical shared-pin differences). Broader RuntimeCases, ownership,
HTTP, STDIO and protocol regressions follow scoped review in Debug/
Release. Use the existing guarded qualification infrastructure,
fresh receipts, before/after graph and raw digests; no heavy overlap
with in-progress SEC04 or the actual macOS consumer. No arbitrary
cleanup, graph switch or lowered build guard. Preserve prior
attempts. Do not equate this preparation or standalone budget
probe with complete implementation or RC1 admission.

Remaining separate tasks: A1–A5 contract disposition/security review
(metadata caching, issuer/client storage contract, private_key_jwt
authentication versus A6), H4 observer and real writer qualification,
official conformance runner portability, stable graph/security,
platform matrix, API/docs/ownership/custody and final integration.
