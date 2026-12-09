# RC1 OAuth A1–A5 contract disposition

Status: SCOPE_RATIFIED / SOURCE_CANDIDATE_PREPARED_NOT_RUN / REVIEW_REQUIRED.
Independent Wave 1, S08-T02 and S09-T03/T04 task; #23 remains active.
Base cd5ee57592d39f86972c7037f5c443206e9f256b, tree be92625084763c72ac441f68d45e741771af13f7. No dependency, public product, platform,
frozen protocol or prior admission change. No A6 implementation.

## Proposed bounded RC1 contract

Reviewed actual Configuration, Discovery, Flow, OAuthClient, Support,
TokenStore, HTTPClientTransport and test sources against frozen
[client registration](../../../Reference/Protocol/docs/specification/2026-07-28/basic/authorization/client-registration.mdx),
[authorization discovery](../../../Reference/Protocol/docs/specification/2026-07-28/basic/authorization/authorization-server-discovery.mdx)
and [authorization](../../../Reference/Protocol/docs/specification/2026-07-28/basic/authorization/index.mdx)
authorities. All 25 historical required auth scenarios SUCCESS in both
configurations on the earlier reviewed SDK; no new native evidence here.

- Metadata: preserve explicit discovery on a fresh 401, lazy server metadata
  within the selected session and issuer/resource validation; do not promise
  a general HTTP cache respecting expiry/cache directives. Frozen client
  registration's cache recommendation concerns authorization servers fetching
  client metadata documents, not this SDK's general client discovery cache.
  The original ADR-0006 cache aspiration is proposed deferred; explicit
  maintainer disposition before public freeze.
- Identity: existing none/basic/post for supported token endpoint client
  authentication; private_key_jwt is optional (MAY in frozen client metadata
  document registration); do not conflate it with client credentials grant.
  Proposed explicit non-goal for RC1, not a silent ADR rewrite. No new public
  auth method or signing key API. Hosts can use independent HTTPClientAuthorizing
  implementations. Existing A6 non-goals unchanged.
- Storage: one active StoredAuthorization record keyed by exact endpoint,
  contains issuer/resource/client ID and associated credentials, separate
  in-memory registration identity per issuer. Host owns protected storage.
  Not a simultaneous multi-account store or built-in Keychain. Preserve
  migration/delete/commit semantics; document explicit proposed clarification
  of historical tuple-key wording. Actual durable restart, host/browser and
  lifecycle/concurrency/redirect/security review are separate open evidence.
  Do not declare arbitrary host HTTP client configurations safe.

## A2 source change

Test-first baseline 6acd7b3ad7d3f4e6ee142eb1c86ae41f77ac40d7, tree 4f0e2322bf3a6fdce63e10ec35c13b87e580bf02, 4 named functions / 7 cases,
native NOT_RUN. New bounded behavior rejects a DCR advertisement containing
only unsupported nonempty authentication methods, rejects an explicitly
unknown or non-string assigned method instead of inferring another, and
requires a nonempty secret for an assigned/inferred secret method.
Preserve existing positive none/basic/post flows and the historical
missing-method inference (separate RFC/default review if needed).
The change uses existing OAuthClientError cases, no public API addition.
No vulnerability classification; synthetic contract tests only.

Run the same seven controls against baseline then candidate and verify
the actual named outcomes, plus OAuthClientDiscoveryAndIdentity,
OAuthClientCodeFlow, OAuthClientScopesAndRefresh, OAuthClientLifecycle,
WWWAuthenticateParsing and HTTP client retry controls on approved native
Debug/Release hosts. No real credentials; private raw context retained.
No heavy run while SEC04 or another exclusive host lane is active.
No expected-failure manipulation. Recheck all 25 frozen required auth
scenarios on the final shipping graph. Scope the result to the exact source.
All broader lifecycle/redirect/host trust review and final admission open.


## Maintainer scope decision — 2026-12-08

The maintainer accepted continuing with the previously proposed narrow
A1–A5 contract disposition: no additional general metadata cache for
RC1; no private_key_jwt implementation as a prerequisite to RC1;
endpoint-keyed active host-owned storage retaining issuer, resource
and client identity. These clarify the historical ADR aspiration for
the RC1 SDK and do not rewrite donor provenance or frozen normative
references. No multi-account storage, host browser/Keychain runtime,
new A6 feature or public API added.

This is scope ratification only. Actual selected A2 correction at
b3738c7c6e31fd1691681373309564fa23a4f442, tree a5199aad7229e6720c0baede27ed6b68af864e3e, remains
PREPARED_NOT_RUN. Broader lifecycle/redirect/credential migration,
same-client authorization-context and catalog retention (D5), real
provider, host persistence, native platform and exact final graph
qualification remain open. No security or API-freeze admission.
