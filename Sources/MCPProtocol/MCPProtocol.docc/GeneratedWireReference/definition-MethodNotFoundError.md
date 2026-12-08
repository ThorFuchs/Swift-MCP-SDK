# ``MCPProtocol/FrozenWireDefinition/MethodNotFoundError``

A JSON-RPC error indicating that the requested method does not exist or is not available.

> Note: This schema-derived description remains under semantic review.

This error uses JSON-RPC code `-32601` and carries a required message.

Frozen schema required members: `code`, `message`.

Other declared members are optional in the frozen schema: `data`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
