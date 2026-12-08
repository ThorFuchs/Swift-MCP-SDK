# ``MCPProtocol/FrozenWireDefinition/Notification``

A base notification shape requiring a method string and allowing a parameters object.

> Note: This schema-derived description remains under semantic review.

The base shape has a method and optional object parameters; it is distinct from a complete JSON-RPC envelope.

Frozen schema required members: `method`.

Other declared members are optional in the frozen schema: `params`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
