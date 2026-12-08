# ``MCPProtocol/FrozenWireDefinition/CompleteResult``

The result returned by the server for a `completion/complete` request.

> Note: This schema-derived description remains under semantic review.

The completion object carries suggested values and may describe the total or whether additional values exist.

Frozen schema required members: `completion`, `resultType`.

Other declared members are optional in the frozen schema: `_meta`.

The SDK overlay requires the complete result type and caps completion values at 100.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
