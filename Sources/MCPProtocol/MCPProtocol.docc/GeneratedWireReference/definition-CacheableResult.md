# ``MCPProtocol/FrozenWireDefinition/CacheableResult``

The frozen schema describes this definition: A result that supports a time-to-live (TTL) hint for client-side caching.

> Note: This schema-derived description remains under semantic review.

The frozen JSON Schema requires integer ttlMs, while the pinned TypeScript reference says number. A private cache must not be shared across authorization contexts; ttlMs zero is immediately stale guidance, not an automatic SDK cache guarantee.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
