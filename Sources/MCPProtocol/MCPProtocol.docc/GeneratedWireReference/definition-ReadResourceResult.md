# ``MCPProtocol/FrozenWireDefinition/ReadResourceResult``

The result returned by the server for a `resources/read` request.

> Note: This schema-derived description remains under semantic review.

The result contains resource contents and the required cache hints.

Frozen schema required members: `cacheScope`, `contents`, `resultType`, `ttlMs`.

Other declared members are optional in the frozen schema: `_meta`.

The SDK overlays the complete result type when preparing this definition. Schema validation alone does not establish application or transport success. The referenced cacheable-result schema uses integer ttlMs while the pinned TypeScript reference says number; that authority difference remains unresolved.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
