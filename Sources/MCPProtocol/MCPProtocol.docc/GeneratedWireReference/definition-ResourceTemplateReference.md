# ``MCPProtocol/FrozenWireDefinition/ResourceTemplateReference``

A reference to a resource or resource template definition.

> Note: This schema-derived description remains under semantic review.

The reference uses the `ref/resource` discriminator and a URI.

Frozen schema required members: `type`, `uri`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
