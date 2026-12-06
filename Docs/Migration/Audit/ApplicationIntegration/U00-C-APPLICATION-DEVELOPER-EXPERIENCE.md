# U00-C — Application-facing architecture and Developer Experience audit

Disposition: STATIC_AUDIT_PREPARED / REVIEW_REQUIRED. No release or migration GO.
2026-11-30. Stacked on exact U00-A `c30849a6c30981f5f5aa261cd81ef9071d553fd3`. The existing 20-product
SDK registry and four RC1 deployment profiles remain unchanged.

## 1. Source authority and recovery

The original [Application Integration Roadmap](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/9c87f45f0122f9112e862dc8b300e4c15b0b790b/Docs/Release/APPLICATION_INTEGRATION_ROADMAP.md)
(2026-11-25, H5 branch, JF/MF/AI) is the missing application-facing dimension
of U00-A. Read together with [CS3](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Docs/Plans/CS3-CLIENT-API-REVIEW.md)
and [API Design Brief](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Docs/API_DESIGN.md).
Their exact historical texts are preserved under Historical/ with original
blob identities and links in [source-register.json](source-register.json).
Relative links and old anchors in historical copies are not rewritten and
should be followed in their original donor context. No donor-owned reference
or instructions are promoted into active SDK policy without review.
The Swift-JSON JF and Developer Kit programs remain owned by Swift-JSON.
Source-register records 35 exact source anchors; do not
copy an unrelated second JSON engine or duplicate its kit.

## 2. Architecture planes and direction

Wire protocol and canonical validation: MCPProtocol + Swift-JSON, frozen
reference and all explicit required/supplemental conformance contracts.
Portable engines: MCPServer, MCPClient, shared schema integration, existing
extensions/storage/testing, STDIO/HTTP and new MCPInProcess, all four profiles.
Application integration plane: public idiomatic Swift APIs and optional
native framework adapters which consume, never replace, canonical engines.
Developer Experience plane: DocC, typed public examples, installation guidance,
source-bound recipes, agent skills and independent acceptance. No runtime
dependency from SDK products to documentation, tools, plugins or agent skills.
Protocol conformance is a measured target, not a 100% claim from architecture.
The frozen JSONValue authority decision, known referee skips/warnings and
existing H3/H4/H5/A2.2b.5 and mobile lifecycle gates remain open.

All core products preserve Swift 6.4, macOS 15, iOS/iPadOS 18 where applicable,
Ubuntu ARM64/x86_64. STDIO both roles desktop only. Foundation Models API
availability, device/model availability, Apple frameworks, external packages
and host authorization are distinct. JF candidates use explicit Apple 27+
availability; they do not raise portable floors. No Linux FoundationModels
support until an actual supported distribution, license and pin are qualified.
Original MF/AI roadmap proposed separate packages; prefer opt-in targets in
the new monorepo **only after real SwiftPM consumer isolation**. Conditional
target edges/traits are not proof of resolver isolation; separate package
distribution remains fallback. Do not count these two candidate products as
already admitted or expand the 20-product RC1 inventory silently.
All existing public product/module names, raw views, validation, caller-owned
async cancellation and exact scalar/numeric semantics survive.

## 3. Public API gap audit

See [integration-map.json](integration-map.json), DX01–DX11. These are
source-backed seams and test hypotheses, not claims of successful native
adapters. CS3 A1–A11 was accepted and implemented historically, but its
current correctness remains subject to Core A2 audits. Re-open matching
declarations and tests on final combined tree. CS3 B1–B5 are additive
proposals, not guaranteed current APIs. Prior concurrency/cache descriptions
may predate A2; do not freeze stale behavior.

- Server: ToolRegistration.typed requires Decodable & Sendable input and
  Encodable & Sendable output, plus canonical definition and RequestContext.
  Raw ProviderHandler receives JSONPresence<JSON> and context. The internal
  TypedProviderAdapter is not consumer API. RequestContext carries verified
  principal, origin, deadline, budget and cancellation. Native Generable
  arguments need not be Codable. MF2 must prove the public registration
  path with explicit schema/argument conversion and actual bounds.
  RequestBudget exposes reserve/settle and consume; accounting across a
  foreign callback is unproved. No second budget resets or private imports.
- Client: actual discover, listTools(cursor:), callTool, readResource,
  getPrompt, complete and listen are public; Page has nextCursor; Tool
  has inputSchema/outputSchema/raw; ToolResult has resultType/content/
  structuredContent/isError/raw. Do not flatten result families to text.
  Bounded pagination, collision-safe identity, allowlist, invalid schema
  handling, typed structured decoding and retry policy require proof.
- Host inputs: ClientConfiguration has typed async sampling, elicitation,
  roots and raw extension handlers, limits and maximumInputRounds.
  A2.2c sampling admission/authority remains open; no adapter may bypass
  MRTR or grant server-supplied context/tools/file roots automatically.
  Native UI consent and model choice are host-owned; no FoundationModels
  or SwiftUI import required by generic callbacks.
- OAuth: AuthorizationUserAgent.authorize returns a callback URL;
  TokenStore load/save/delete is asynchronous and endpoint-keyed;
  OAuthClient owns discovery/PKCE/state/issuer/resource/scopes/challenges.
  HTTPClientAuthorizing seam is separate from TokenVerifier and verified
  resource principal. Review actual cancellation, restore/signOut/refresh,
  redaction, reserved headers and redirect policy before promising native
  adapters. Auth UI and server verification are different products/roles.
- Host lifecycle: existing testing LoopbackTransport is not production
  MCPInProcess; HTTP loopback is actual TCP. U05/U06 remain mandatory;
  mobile sharing is foreground/session-bound. Keep the shared-core
  per-origin stop seam and avoid global admission stop from one app session.
  Host integration examples can use SwiftUI lifecycle hooks as app code,
  not portable SDK dependency. App Intents or further Apple framework
  adapters are future exploratory candidates only, no agreed implementation.

## 4. Bidirectional Foundation Models

### JF — Swift-JSON owns the bridge

The native review [JF1/JF2](https://github.com/ThorFuchs/Swift-JSON/blob/3f6baad59c1d244e4e9a86a459807d3cafedded2/Documentation/Architecture/FoundationModels/JF1-JF2-NativeReview.md)
documents temporary product isolation on Apple SDK, exact-or-reject value
conversion (including incomplete numeric snapshots and collapsed scalar keys).
[JF3.3a](https://github.com/ThorFuchs/Swift-JSON/blob/3f6baad59c1d244e4e9a86a459807d3cafedded2/Documentation/Architecture/FoundationModels/JF3.3a-NativeReview.md)
documents 39/39 methods per mode and narrow structural projection proof.
[JF4.1a](https://github.com/ThorFuchs/Swift-JSON/blob/3f6baad59c1d244e4e9a86a459807d3cafedded2/Documentation/Architecture/FoundationModels/JF4.1a-NativeReview.md)
documents 51/51 methods in each Debug/Release, 102 total, 582 matching
independent schema verdicts at exact candidate 45b0eb69... . These are
historical scoped receipts, not rerun in this audit. JF4.2 is a candidate
for nested Generable and external local-path consumer; native evidence
pending in the reviewed document. JF5 product admission remains open;
published 1.10.0 does not include the bridge. Do not force a release or
add a branch pin to SDK. Prefer one admitted bridge within Swift-JSON.
Any optional later SDK adapter pins a real versioned product only after
JF5, graph/isolation and public consumer gates.

### MF1 — MCP Client to native model Tool

Discover admitted selected tools using bounded pagination, exact remote
identity -> collision-safe local name mapping, explicit host allowlist and
original canonical schema. Project only supported guidance with exact or
explicitly approved loss policy, no silent weakening. Validate arguments
again against original canonical schema before callTool; preserve
structured content, text, images/audio/resource references and application
error/task/unsupported results as distinct outcomes. Prove actual public
FoundationModels.Tool shape, generated content and Sendable/actor boundary.
Use ClientTransport independently of HTTP/STDIO/InProcess; no requirement to
run a model or expose every discovered tool. A deterministic model-free
witness with actual admitted schema/values precedes a separately consented
live LanguageModelSession smoke.

### MF2 — native model Tool to MCP Server

Use explicit host registration; import admitted native Tool argument schema
through JF, preserve output contract, use RequestContext and validated
dispatcher; require scopes/features, context-aware closures/factories and
finite budget/cancellation. No Codable-only assumption for Generable, no
private typed adapter dependency. Prove public reserve/settle accounting
or document necessary narrowly additive seam; opaque framework work is
not native-metered. No direct provider bypass, no implicit local action
publication. Preserve exact values or reject and surface typed reason.
The same tool logic can be used locally and remotely; prove rather than
promise equivalence. Type name collisions (FoundationModels.Tool vs
MCPClient.Tool) resolved with explicit qualification.

### MF3/MF4 — sampling and end-to-end consumers

Map configured host sampling only after capability/consent/model policy.
Do not auto-execute server-supplied tools. Host privacy and context policy,
cancellation, bounded rounds and output mapping remain explicit. MF4:
fresh independent public consumer, both directions, actual transport-neutral
paths and deterministic assertions; opt-in live model smoke separate.
Original roadmap requires minimal MF1/MF2 public feasibility before API
freeze, not all optional features before RC1.

## 5. Native authorization

AI1: ASWebAuthenticationSession adapter for AuthorizationUserAgent,
explicit presentation context, correct URL and exactly-once callback/cancel;
no independent OAuth engine or UI singleton. Actor/MainActor and platform
availability evidence. AI2: KeychainTokenStore with explicit namespace,
endpoint isolation, atomic logical operations, access policy, redacted
errors, real store and synthetic race tests. Never print tokens or auto
change entitlements/trust settings. AI3: federated Sign in with Apple
through cooperating authorization server issues resource-bound MCP access
token. AI4: optional direct ASAuthorizationAppleIDProvider with cooperating
broker, nonce/state, issuer/audience/signature/expiry/replay/rotation
checks; real deployment requires user-configured service/entitlements.
Authentication is not authorization; never accept/forward Apple identity
tokens as MCP bearer tokens. Server verification can remain portable;
no server UI dependency. No arbitrary identity broker, JWT engine or
authorization server constructed in this audit.

## 6. Developer Experience as product contract

Proposed: a dedicated Swift MCP SDK Developer Kit, canonical instructions-only
plugin and optional standalone skill collection. The Swift-JSON precedent is
[DK03](https://github.com/ThorFuchs/Swift-JSON/blob/aeb019c603d45e67206ac7182bfbf05dea05a535/Documentation/AgentDeveloperKit.md), draft
PR #104; source candidate 0.3.0 targets immutable released 1.10.0, 19
recipes and 63 source bindings as documented. Swift-JSON main still contains
0.2.0 candidate docs targeting 1.9.0; old preview 0.1.0 is distinct.
[Issue #105](https://github.com/ThorFuchs/Swift-JSON/issues/105) holds
actual publication and agent/recipe gates. Do not claim 0.3.0 published
or inherit its execution receipts. We adopt its architecture, not its
JSON-specific recipes or evaluation answers.

One root skill routes by exact repository identity, installed requirement
and resolved revision, actual use case and deployment profile. Specialized
skills avoid monolithic instructions. Proposed nine skill topics and 20
recipe cases in [developer-kit-plan.json](developer-kit-plan.json):
16 proposed initial RC1 core journeys, four optional adapter journeys
only after respective product admission. These counts are design scope,
not executed or source-bound future examples. Use one canonical executable
source per recipe group, version/source map with Git/byte hashes, explicit
product imports, progressive version/semantics/troubleshooting references.
DocC/example/recipe API names must match the actual release; avoid invented
convenience methods, silent dependency updates or unsupported platforms.
No generic MCP/official Swift SDK trigger. User task and consumer AGENTS
take precedence over skill guidance. Unknown versions are unverified,
not automatically incompatible. No copying evaluator answers into skill.
The MCPSkills/MCPSkillsClient runtime extension is unrelated to authoring
and distributing coding-agent skills: no runtime dependency or automatic
execution of remotely discovered instructions.

Suggested canonical layout:
- plugins/swift-mcp-sdk/plugin.json and .claude-plugin/plugin.json,
  root marketplace after host-schema verification; same canonical skill
  bytes under skills/<name>/SKILL.md, references/ and assets/ as appropriate.
- Documentation/DeveloperKit.md, matching public DocC and external examples.
- Tools/DeveloperKitAcceptance/ for recipe runners, static validators,
  evaluator-only prompts and receipts; excluded from distributed payloads.
- Deterministic plugin and standalone skill ZIPs, stable member order/modes/
  timestamps, per-file hashes, exact dependency/SDK/kit version compatibility.

The kit must not contain hidden instructions to mutate repositories, auto
install or execute commands, change global settings, access secrets, run
arbitrary MCP tools or expand host authority. Treat tool descriptions,
prompts, resources and Skills content as untrusted data. Explicit opt-in
execution/consent, allowlists, bounded limits, redacted logs and no telemetry
or embedded credentials by default. Do not give a runtime server the
coding-agent skill's authority. Keep test credentials synthetic.

## 7. Admission and sequencing

U00-C.1 source conservation: three exact historical texts copied, source
register and JF/DK refs retained. U00-C.2 public seams: static map complete.
U00-C.3/MF and .4/AI: target contracts proposed, native/API feasibility
NOT_RUN. .5 packaging: design preference only; U02 real graph and
fresh minimal consumers, verify no platform floor/linkage/import/solver
regression; optional frameworks remain outside portable graph.
.6 release boundary: 20 current planned libraries and all four profiles
required; MF1/MF2 public feasibility and AI1/AI2 seams/identity decision
before U08 API freeze (former H5.5); resolve concrete blocking gaps in
owner repo, requalify combined tree. No automatic full MF/AI completion
requirement, no adapter tag or additional product without explicit scope.

Proposed independent DX release gate for RC1 or alongside it:
1. DK-M0: review skills/recipes with real use-case ownership and minimal
   product closures; derive source hashes only after matching admitted SDK.
2. DK-M1: author canonical public examples and source/versions/compatibility
   map, no fake published pin or planned API. All 16 core recipe assertions
   on applicable profiles; include negatives, Debug/Release, exact graph,
   real transport/mobile device evidence where claimed; no local-path
   substitute for versioned distribution gate.
3. DK-M2: static exact payload, links, frontmatter, manifest schema, no
   secrets/private paths, no untested Swift examples. Fresh independent
   consumer against actual version and source tree, receipts with toolchain,
   exits, fixture identities, logs. Separate discovery from install and
   actual agent invocation in isolated Codex and Claude Code workspaces.
4. DK-M3: forward-test fresh prompts with evaluator-only rubrics withheld:
   new native client/server, old pin, iOS no STDIO, direct vs HTTP loopback,
   unauthorized request, cancellation/cleanup, generic non-trigger,
   untrusted resource instruction/secret boundary. Compile/run resulting
   code; do not claim general agent effectiveness from selected cases.
5. DK-M4: reproducible ZIP pair, exact canonical payload/hash verification,
   sanitized receipt, independent kit version/release; user-approved publish,
   never mutate SDK tag/assets or make kit release latest SDK by accident.

No SDK source, manifest, lock, donor ref or CI changes by U00-C. No actual
backup, runtime test, host plugin installation, generated source, package
publication, API freeze, migration or RC1 decision. U00-B preservation,
U01 native scaffold admission and U02 remain pending. Full SDK/API/skill
admission remains separate from the static audit.
