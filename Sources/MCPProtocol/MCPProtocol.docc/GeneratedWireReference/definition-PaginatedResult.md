# ``MCPProtocol/FrozenWireDefinition/PaginatedResult``

A result shape requiring `resultType` and allowing a next cursor and metadata.

> Note: This schema-derived description remains under semantic review.

The optional next cursor can be passed back to request another page.

Frozen schema required members: `resultType`.

Other declared members are optional in the frozen schema: `_meta`, `nextCursor`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
