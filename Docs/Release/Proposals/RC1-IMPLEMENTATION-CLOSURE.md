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
