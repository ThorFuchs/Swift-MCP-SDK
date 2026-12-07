# ``MCPProtocol/FrozenWireDefinition/PaginatedRequest``

A JSON-RPC request shape with ID, version, method and paginated parameters.

> Note: This schema-derived description remains under semantic review.

The request carries the JSON-RPC envelope and parameters for an operation using pagination.

Frozen schema required members: `id`, `jsonrpc`, `method`, `params`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
