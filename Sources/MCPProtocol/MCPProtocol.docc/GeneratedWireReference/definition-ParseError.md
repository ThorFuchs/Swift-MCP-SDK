# ``MCPProtocol/FrozenWireDefinition/ParseError``

A JSON-RPC error indicating that invalid JSON was received by the server.

> Note: This schema-derived description remains under semantic review.

This error uses JSON-RPC code `-32700` and carries a required message.

Frozen schema required members: `code`, `message`.

Other declared members are optional in the frozen schema: `data`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
