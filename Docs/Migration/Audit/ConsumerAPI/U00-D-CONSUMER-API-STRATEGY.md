# U00-D — Consumer API strategy and abstraction audit

Disposition: STATIC_AUDIT_PREPARED / REVIEW_REQUIRED. Date 2026-11-30.
Parent: 16b3c09618fdd99e6835716b33997d38cc489525. ADR 0002 records the accepted DX/kit scope. This
audit proposes the next design decisions, not a new public API freeze.

## 1. Baselines and method

Start from the 20-product plan and U00-A static graph, U00-C application
integration and accepted ADR 0002. Inspect actual Core 1b44c3c91d9f1ce128401e3ba2679555c11ab700,
HTTP 2cbedd510b15f510c24373ea45ca4fc9cf754cbe, H5 external consumer 9c87f45f0122f9112e862dc8b300e4c15b0b790b, and Swift-JSON JF 3f6baad59c1d244e4e9a86a459807d3cafedded2.
See consumer-journeys.json for 23 additional exact source anchors and
links to the existing 35 U00-C anchors; consumer-product-map.json maps all
20 planned library products to consumer responsibilities. No full symbol
graph, source-wide API scan, SwiftPM evaluation, compiler run, device,
broker or model test is claimed. Existing donor qualifications retain
their original scopes.

## 2. Recommended abstraction strategy

Keep the existing module boundaries: there is no source evidence that
two new client/server engines or a mandatory umbrella product are needed.
The module graph is protocol-oriented; the API teaching/entry points
should be use-case-oriented. Provide progressive disclosure:

L0 exact protocol and expert seams (MCPProtocol, JSON/JSONSchema,
raw ingress/exchange and context); advanced host and transport authors.
L1 semantic core (Client, Server, typed views and registration,
explicit extension products). This should be the normal application API.
L2 composition conveniences: explicit typed declarations, bounded
catalog queries, typed invocation/result helpers, scoped transport
lifetimes and finite profiles. Prefer additive APIs in the existing
owner target; a cross-product composition target only if concrete
consumer tests show a dependency-direction need. No public product
count change, no global singleton or second request engine.
L3 optional native application integration: Foundation Models, Apple
authentication and host-specific adapters. They consume L1/L2 and
canonical Swift-JSON, never become required by portable engines.
Developer Kit/DocC/recipes describe each level, not another runtime.

Keep advanced raw access where supported, typed errors and exact
scalar/numeric/presence semantics. A typed Swift projection is not itself
proof of canonical validity. Distinguish retained raw data and validated
results from public unchecked views. No automatic schema lowering,
auto-execution, discovery implies permission, blanket retries, or
implicit transport ownership. Never trade correctness for shorter code.

## 3. Portable consumer side (Ubuntu and applicable Apple platforms)

### Client: strong starting point, missing symmetry

[Client.swift](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPClient/Client.swift) exposes
init(transport:configuration:), discover(), listTools(cursor:), callTool,
typed resource/prompt/completion/listen and host callbacks. The public
[HTTPClientTransport](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPHTTPClient/HTTPClientTransport.swift)
can be constructed with an endpoint and injected client, default shared
HTTPClient. Client init does not start a transport or discover.

Illustrative existing call sequence (not independently compiled here):
```swift
let client = Client(transport: HTTPClientTransport(endpoint: endpoint))
let description = try await client.discover()
let page = try await client.listTools()
let result = try await client.callTool(selectedName, arguments: argumentsJSON)
```
Endpoint, arguments, selection and host authorization supplied by caller.
One page is not all tools. A successful result is not always a complete
application success: ToolResult exposes resultType, content,
structuredContent, isError and raw. Check before decoding. Its public raw
initializer explicitly does not validate a wire result.
Client.callTool validates structuredContent of complete non-error output
against known catalog metadata when enabled. Do not promise a complete
input-schema check or output-schema validation without the relevant schema
and metadata. MF1/typed convenience must validate original admitted schema.
A2.2d scalar-exact catalog identity still open.

Propose bounded page iteration with explicit completion and failure
(CS3 B1), typed metadata as appropriate (B2), typed arguments and
schema-validated structured output decode (B4) without intermediate
Double/Foundation serialization or blind cast. Preserve raw view and
extension-defined outcomes (e.g. task); no implicit follow-up/task wait.
Type-safe retry classification (B3) must not automatically replay an
uncertain or side-effectful call. Protocol, transport, auth, application
error, limits and cancellation stay distinct. Check public Equatable
contracts and error diagnostic stability before freeze.

### Server: explicit runtime assembly is the larger friction

[ToolRegistration](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/ToolRegistration.swift)
already has typed Codable convenience. It needs a definition JSON plus
Decodable/Sendable input and Encodable/Sendable output. It creates a
complete structured result with empty content. [ResourceProvider](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/ResourceProvider.swift)
and [PromptProvider](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/PromptProvider.swift)
typed conveniences instead encode a full result authored by the host.
Catalog and dispatcher validate; their internal TypedProviderAdapter is
not public. This is real variation in consumer abstraction, not duplicate
runtime code.

[Server.make](https://github.com/ThorFuchs/Swift-MCP-Server/blob/1b44c3c91d9f1ce128401e3ba2679555c11ab700/Sources/MCPServer/Server.swift) takes
explicit info JSON, ServerCatalog, CursorProtector, optional config,
continuation and events, instrumentation/middleware. ResourceProfile
already supplies finite coupled policies. A host must choose key/clock,
principal and access policy, and own provider and transport lifecycle.

Proposed shape: a typed declaration binds authored canonical input/output
schemas to Swift input/output types and a domain handler. Use native
Swift-JSON/JSONSchemaDSL as appropriate; no new schema compiler, automatic
general Codable-to-schema promise or parallel DSL/macros. Add narrow
complete/error/content/result constructors for tools/resources/prompts and
validated typed invocation, sharing existing engines. Make the simple
safe path explicit and small; leave raw JSON definitions/handlers for
extensions and advanced hosts. Separate schema constraints from type
decoding; no silent absent/null defaults. Canonical validation and request
budget remain the authority. Test actual public usage before naming
new Swift types, overloads or module boundaries. No API spelling adopted
by this proposal.

### Composition: host-owned lifetime, not host boilerplate

H5 external consumer [Host.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/9c87f45f0122f9112e862dc8b300e4c15b0b790b/Tools/ExternalConsumer/Sources/HTTPExternalConsumer/Host.swift)
and [Consumer.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/9c87f45f0122f9112e862dc8b300e4c15b0b790b/Tools/ExternalConsumer/Sources/HTTPExternalConsumer/Consumer.swift)
show real assembly burden: identity, explicit synthetic test cursor key,
resource policy, TLS, authority, listener readiness stream, owned task
group, shutdown/join and zero counters. It is a prepared acceptance
fixture, not a minimal production template or successful native run.
Never reuse its synthetic key, token, endpoint or CA as production defaults.
Offer scoped composition helpers for a server/session, not a start-and-forget
singleton. Require readiness after actual binding/start, explicit key/
authority/security choice, finite profile, structured run, error/cancel
cleanup and join. Borrowed HTTPClient must not be shut down by helper;
owned resource must be joined. Shared Server shutdown closes only the
appropriate origin/session, not all admission. STDIO owns/reaps the
selected child and is desktop only; no hidden command search or spawn.
New MCPInProcess must have its own explicit session/identity contract.
Real HTTP loopback is actual HTTP and not local test dispatch. On iOS,
foreground/session lifecycle belongs to the app; no background daemon,
automatic LAN permissions or guaranteed persistent SSE.

Public advanced signatures currently expose external types (e.g.
HTTPClientTransport uses AsyncHTTPClient.HTTPClient and NIO TimeAmount,
HTTPTransport TLSCredentials from NIOHTTPServer, STDIO configuration
uses Subprocess.Executable). Preserve injection for advanced use.
Explore a small normal path without importing those frameworks merely
for common configuration; do not imply that selecting fewer products
proves resolver/build isolation. Count actual imports, explicit products,
application-owned resources and required lifecycle/error handling in
fresh journeys before deciding whether a helper suffices.

## 4. Optional application-native Apple surface

### Foundation Models: two directions, one canonical tool definition

Swift-JSON JF branch [PreparedGeneration.swift](https://github.com/ThorFuchs/Swift-JSON/blob/3f6baad59c1d244e4e9a86a459807d3cafedded2/Tools/FoundationModelsSpike/JF4/PreparedGeneration.swift)
contains JSONPreparedGeneration and JSONGenerableCodec<Value: Generable>.
It explicitly exposes canonical compiled schema, framework schema,
roundtripped document, additions/rewrites, validate, encode/decode and
operation reports; Apple APIs in this candidate are availability-gated
macOS/iOS 27+. The [nested example](https://github.com/ThorFuchs/Swift-JSON/blob/3f6baad59c1d244e4e9a86a459807d3cafedded2/Tools/FoundationModelsSpike/JF4/Consumer/Sources/JF42Consumer/NestedExample.swift)
uses @Generable and @Guide with nested object/array/optional arguments
and .allowLocalObjectDefinitions. Its external consumer is a disposable
local-path package; JF4.2 native and JF5 promotion not admitted. The
previous JF4.1a receipt is scoped Apple qualification, not an SDK bridge
release. No JSONFoundationModels in published Swift-JSON 1.10.0.
Do not use its branch as an SDK release dependency or import spike paths.

Illustrative candidate code taken from JF design (not released):
```swift
@Generable
struct SearchArguments {
    var query: String
    @Guide(.range(1...20)) var limit: Int
}
let codec = try JSONGenerableCodec<SearchArguments>.prepare()
```
The model guide is not validation authority. Retain exact canonical
schema and original values; accept only proven exact or explicitly
authorized projection, otherwise reject. The JF native observations
include large integer rounding, Unicode-key collapse and incomplete
GeneratedContent; isComplete alone is insufficient for fidelity.

MF1: remote MCP Tool metadata -> admitted native Tool wrapper ->
LanguageModelSession or other native host. Bounded catalog, stable
collision-safe names, explicit allowlist and refresh generation binding;
canonical validation before callTool. Typed supported output mapping,
application error, task/extension, unknown content, multimodal fidelity.
Host must approve tool effects and context. No automatic discovery-to-tool
execution. MF2: native FoundationModels.Tool -> explicit MCP registration
via public ToolRegistration and dispatcher with scopes, requiredFeatures,
RequestContext and bounded conversion. Generable alone does not imply
Codable or Sendable; do not force it through ToolRegistration.typed
without actual conformance. Preserve domain implementation independent
of framework and transport. Use public raw ProviderHandler with canonical
conversion if sufficient. Prove bridge accounting through public budget
reserve/settle or identify an additive owner seam; opaque framework work
is outside native metering. No private adapter or duplicate validation
engine. Before freeze, actual public SDK Tool/Generable shapes, actor
transfer, cancellation and canonical result semantics must pass minimal
MF1/MF2 probes. Separate deterministic no-model tests from opt-in live
model smoke. MF3 sampling uses ClientConfiguration.sampling and typed
responses with host model selection, consent, resource/privacy limits,
no automatic server-supplied tool execution. Frozen authority and A2
contracts remain gates.

Propose optional MCPFoundationModels within monorepo only after resolver,
link and availability isolation and a versioned JF product. Linux remains
portable Swift/Codable/JSON by default; do not assume a Linux Foundation
Models distribution or specific model availability. No obligatory Apple
imports on common SDK products, no higher portable deployment floor.

### Native Apple authorization: separate identity and resource authority

Existing AuthorizationUserAgent.authorize is a Sendable async URL callback
seam, TokenStore has load/save/delete keyed by endpoint, OAuthClient owns
challenge/PKCE/state/issuer/resource/scope flow; TokenVerifier belongs to
resource server and verifies actual access token cryptography and claims.
See [Configuration.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPClientAuthorization/Configuration.swift),
[TokenStore.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPClientAuthorization/TokenStore.swift),
[TokenVerifier.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/2cbedd510b15f510c24373ea45ca4fc9cf754cbe/Sources/MCPHTTPAuthorization/TokenVerifier.swift).
OAuthClient.isAuthorized is a current boolean, not a documented state
stream. UI state/cancellation/race contract (CS3 B5, H5) needs review.

AI1 optional Apple adapter: ASWebAuthenticationSession with host-provided
presentation context, correct callback, exactly-once completion/cancel,
MainActor boundary. AI2 Keychain: explicit namespace/access policy and
endpoint/resource separation, atomic logical save/load/delete and
signOut/refresh/cancellation race tests. No credential logs, hidden
entitlement changes or globally managed token storage.
AI3 preferred federated Sign in with Apple:
native app -> OAuth user agent -> cooperating authorization server
(which can offer Apple login) -> resource-bound MCP access token ->
existing MCPHTTPAuthorization/TokenVerifier. AI4 native Apple ID login
through explicitly cooperating broker is optional, distinct; validates
nonce/state/issuer/audience/signature/expiry/replay before issuing a
separate resource token. Apple identity or Apple API access token is
not MCP authorization. Do not implement an authorization server inside
SDK or assume arbitrary MCP servers accept Apple identities. App-specific
Apple IDs, entitlements and issuer/broker setup are host obligations.
No actual Apple login or Keychain adapter proven by this audit.

## 5. All products and extensions as a consumer surface

Keep MCPTasksClient and MCPSkillsClient wrappers on the same Client;
extension activation explicit via actual negotiated capabilities.
Tasks exposes separate ToolCallOutcome, wait/follow and durable store;
A2.3 qualification remains authoritative. Skills verifies manifest,
content and digest; does not grant authority to execute remotely supplied
instructions. MCPApps supplies server-side UI resource and metadata,
not a native or web client renderer: Docs/APPS explicitly lists host
ui/* messages as outside implementation. Do not count host rendering as
implemented or silently add new public renderer scope to RC1. If user
requires it, separately design host sandbox/consent/CSP and qualification.
Observability and test products stay opt-in. Two internal targets remain
internal. No mandatory application facade, new root SDK library, runtime
macro framework or public re-export in current decision.

## 6. Concrete source drift and acceptance

H5 [Exchange.swift](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/9c87f45f0122f9112e862dc8b300e4c15b0b790b/Tools/ExternalConsumer/Sources/HTTPExternalConsumer/Exchange.swift)
still asserts contents[0].objectValue and prompt.objectValue.
Current Core Client.readResource returns [ResourceContents] and getPrompt
returns PromptResult; their inspected declarations do not expose those
members. This is a concrete source-level API mismatch to reconcile on
the combined current-Core graph, not an observed native compiler failure.
Adapt to typed resource cases/PromptResult.messages while preserving
the exact behavior assertions. H5 external consumer uses older Core;
do not reinterpret its authored code as current public API qualification.
Historical CS3 says every view retains raw, while actual ResourceContents
enum has text/blob, uri, mimeType and bytes but no raw member; Content
known cases also do not carry per-block raw. ToolResult/PromptResult
retain whole raw. Resolve raw-fidelity/documentation scope explicitly
(no global claim all projections preserve raw). Add a focused test
and decide whether raw resource response/view needs an additive API.
Keep TasksClient tuples/typed state and sampling numeric projection in
active A2 audits, not silent unrelated changes. No private members
used merely to make a demo compile.

## 7. Proposed pre-freeze and recipe gates

CA01–CA12 in consumer-journeys.json are review items. Ten named consumer
journeys bind relevant products, exact source anchors, observed seams,
gap and ADR0002 recipe IDs. Profile A/B/C/D required coverage stays
unchanged. For each, use actual versioned external consumer when final
graph permits, with minimal product declarations, explicit imported
external types, dependency floor and build/link identity, public API only,
actual Debug/Release execution and negative behavior assertions.
Measure developer friction as app-owned policy choices versus accidental
boilerplate, avoid arbitrary line-count goals. Report what host owns,
how it cancels and what error/partial state it observes. Preserve advanced
path with the same engine and test that both entry levels agree.
No speculative protocol redesign. Resolve CA01–CA07 by prototype and
review on exact API before U08; only actual blocking gaps require
pre-freeze changes, additive conveniences can follow. MF1/MF2 and AI1/AI2
interface feasibility plus identity decision before freeze per ADR0002;
full optional adapter release separately admitted. H5 reconciliation
and all existing platform/security/conformance gates mandatory.
The 16 core Developer Kit journeys are agreed RC1-accompanying scope,
four optional recipes only once actual adapters admitted. Skill names,
source/version compatibility, compiled examples and independent host
evaluation must follow actual public APIs, not these conceptual sketches.

## 8. Disposition

Keep the existing 20-library target graph. Recommend progressive
application-facing APIs and owner-local convenience rather than
reorganizing conserved modules. These are proposed abstractions pending
maintainer review; no new symbol names, product, dependency or API freeze.
No source transplant, native test, actual API/ABI inventory, verified
backup, model invocation, device run, release, CI dispatch or merge.
U00-B, U01 and U02 still pending. No donor ref changes.
