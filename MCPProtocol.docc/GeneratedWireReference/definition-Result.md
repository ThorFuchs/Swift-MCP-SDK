# ``MCPProtocol/FrozenWireDefinition/Result``

Common result fields.

> Note: This schema-derived description remains under semantic review.

The common result shape requires a result-type string and may carry result metadata.

Frozen schema required members: `resultType`.

Other declared members are optional in the frozen schema: `_meta`.

The frozen Result schema requires `resultType`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
