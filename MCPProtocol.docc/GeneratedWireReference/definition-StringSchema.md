# ``MCPProtocol/FrozenWireDefinition/StringSchema``

The frozen schema for a string input description; it permits optional length limits, a default and a declared format.

> Note: This schema-derived description remains under semantic review.

This describes an elicitation input and can specify a default, format and length bounds.

Frozen schema required members: `type`.

Other declared members are optional in the frozen schema: `default`, `description`, `format`, `maxLength`, `minLength`, `title`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
