# ``MCPProtocol/FrozenWireDefinition/JSONRPCRequest``

A request that expects a response.

> Note: This schema-derived description remains under semantic review.

The frozen object requires an ID, JSON-RPC version and method; parameters are optional.

Frozen schema required members: `id`, `jsonrpc`, `method`.

Other declared members are optional in the frozen schema: `params`.

The raw schema does not itself forbid result or error fields; envelope exclusivity is a separate protocol concern.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
