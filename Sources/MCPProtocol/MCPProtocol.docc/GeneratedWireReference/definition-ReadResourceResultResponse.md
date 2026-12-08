# ``MCPProtocol/FrozenWireDefinition/ReadResourceResultResponse``

A successful response from the server for a `resources/read` request.

> Note: This schema-derived description remains under semantic review.

The JSON-RPC result envelope can contain completed resource contents or an input-required result.

Frozen schema required members: `id`, `jsonrpc`, `result`.

The result may be the named result or InputRequiredResult; a JSON-RPC response does not itself prove final completion.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
