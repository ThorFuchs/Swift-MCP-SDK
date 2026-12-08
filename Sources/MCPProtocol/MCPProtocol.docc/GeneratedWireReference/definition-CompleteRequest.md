# ``MCPProtocol/FrozenWireDefinition/CompleteRequest``

A request from the client to the server, to ask for completion options.

> Note: This schema-derived description remains under semantic review.

The request uses `completion/complete` with an ID, JSON-RPC version and completion parameters.

Frozen schema required members: `id`, `jsonrpc`, `method`, `params`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
