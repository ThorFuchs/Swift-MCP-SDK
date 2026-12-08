# ``MCPProtocol/FrozenWireDefinition/JSONRPCNotification``

A notification which does not expect a response.

> Note: This schema-derived description remains under semantic review.

The frozen object requires JSON-RPC version and method; parameters are optional.

Frozen schema required members: `jsonrpc`, `method`.

Other declared members are optional in the frozen schema: `params`.

The raw schema does not itself forbid an ID; notification semantics and silence are separate protocol concerns.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
