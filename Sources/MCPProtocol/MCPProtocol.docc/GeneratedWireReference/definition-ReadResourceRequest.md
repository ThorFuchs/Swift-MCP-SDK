# ``MCPProtocol/FrozenWireDefinition/ReadResourceRequest``

Sent from the client to the server, to read a specific resource URI.

> Note: This schema-derived description remains under semantic review.

The request uses `resources/read` to ask for a resource identified by URI.

Frozen schema required members: `id`, `jsonrpc`, `method`, `params`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
