# ``MCPProtocol/FrozenWireDefinition/CacheableResult``

A result that supports a time-to-live (TTL) hint for client-side caching.

> Note: This schema-derived description remains under semantic review.

The result carries a cache scope and a time-to-live hint in milliseconds; the schema requires both fields and a result type.

Frozen schema required members: `cacheScope`, `resultType`, `ttlMs`.

Other declared members are optional in the frozen schema: `_meta`.

The frozen JSON Schema requires integer ttlMs, while the pinned TypeScript reference says number. A private cache must not be shared across authorization contexts; ttlMs zero is immediately stale guidance, not an automatic SDK cache guarantee. The frozen schema requires a nonnegative `ttlMs`; this is a caching hint rather than an SDK cache implementation.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
