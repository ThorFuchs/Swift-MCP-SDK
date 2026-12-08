# ``MCPProtocol/FrozenWireDefinition/EmptyResult``

The frozen common-result shape referenced by the empty-result alias.

> Note: This schema-derived description remains under semantic review.

This alias selects the common `Result` schema; it is not a separate zero-field object shape.

The referenced Result schema requires `resultType`; the name does not assert that a literal empty object validates.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
