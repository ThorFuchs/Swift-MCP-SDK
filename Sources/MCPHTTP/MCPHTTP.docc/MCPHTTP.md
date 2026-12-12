# ``MCPHTTP``

Serve modern MCP POST requests through a bounded, caller-owned HTTP/TLS listener.

``HTTPTransport`` consumes raw bounded bytes and uses the original server admission
account/generation for JSON responses or request-scoped SSE. ``HTTPAccessPolicy``
connects verified resource-server authority. ``AuthorityPolicy`` checks actual bind
context, Host and Origin. ``ToolHeaderMapping`` validates permitted nested declarations
and exact scalar body mirrors. GET and DELETE on the MCP endpoint return 405.

Construction owns no listener. The transport is one-shot: calling shutdown before
run is a no-op, and a later run may start normally. Once run has begun, shutdown
requests that listener to stop; callers await their run task for the joined result.
Run owns accepted connections, producer tasks and acknowledged writers. Shutdown
drains its own streams; parent cancellation joins accepted handlers. Connection, header, body, work and I/O
ceilings remain independent. There are no legacy sessions, GET streams or replay logs.

Prompt peer cancellation before the first head is qualified on macOS27 with the
approved one-file NIO candidate. Each consuming host currently declares that local
candidate explicitly; inheriting the server package's local edge alone was not reliable.
Public packaging requires an approved upstream fix. The native consumer exercises TLS,
Host rejection, injected authorization and joined shutdown through this actual API.

## Protected local IPC

`HTTPTransport.Security.loopbackProtected` is an explicit opt-in for literal
`127.0.0.1` or `::1` only. It uses plain HTTP, the same request authorization
and principal/scope/ownership path as TLS protected resources, and no OAuth
metadata routing. It is not a general OAuth protected-resource transport.
Never forward or proxy this listener onto another interface. Loopback does not
protect bearer credentials against local interception or impersonation by
privileged processes. The host owns per-client token issuance, storage,
verification, authorization and revocation.

Configure `AuthorityPolicy` with literal loopback authorities (and the actual
bound port via `portPolicy: .boundListener`); use an empty Origin allowlist for
native clients unless a specific browser origin is intentionally trusted.
The existing Host/Origin/admission checks run before authentication. The
transport rejects absent/unsupported credentials with 401/Bearer and malformed
or duplicate Bearer syntax with 400 before the host verifier. A host policy
can use `HTTPBearerCredentials.token(in:)` to extract the bounded credential;
it must verify it on every request and return the verified principal or a
credential-safe `HTTPAccessFailure` (401 with Bearer challenge for invalid or
revoked tokens, 403 for denied scope). Its `metadata(path:)` can return nil
for all paths. Discovery remains exclusive to the existing TLS mode.

Use an independent host-supplied `HTTPClientAuthorizing` that pins the exact
literal-loopback HTTP endpoint, with a dedicated AsyncHTTPClient configured
with redirects disallowed and no proxy. Do not send a local IPC token to
any other endpoint. The SDK's generic HTTP client does not own that host's
credential-routing policy.

Revoking a token prevents subsequent authenticated requests when the host
verifier checks its registry. To revoke already admitted subscriptions, call
`Server.revokeSubscriptions(for:)` with the corresponding verified principal.
The transport's normal caller-owned shutdown contract is unchanged.

## Topics

### Transport and policy
- ``HTTPTransport``
- ``HTTPAccessPolicy``
- ``HTTPBearerCredentials``
- ``AuthorityPolicy``
- ``HTTPAdmission``
- ``ToolHeaderMapping``
