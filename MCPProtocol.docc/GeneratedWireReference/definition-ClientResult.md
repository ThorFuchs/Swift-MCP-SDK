# ``MCPProtocol/FrozenWireDefinition/ClientResult``

The frozen common-result shape referenced by the client-result alias.

> Note: This schema-derived description remains under semantic review.

This alias selects the common result definition rather than adding a separate client-result shape.

The referenced Result schema requires `resultType`; this is not an assertion that any empty object validates.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
