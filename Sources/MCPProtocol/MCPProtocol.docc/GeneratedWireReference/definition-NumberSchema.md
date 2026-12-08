# ``MCPProtocol/FrozenWireDefinition/NumberSchema``

The frozen schema for a numeric input description; its `type` is `integer` or `number`, with optional bounds and default.

> Note: This schema-derived description remains under semantic review.

This describes an elicitation input and can specify a numeric default and bounds.

Frozen schema required members: `type`.

Other declared members are optional in the frozen schema: `default`, `description`, `maximum`, `minimum`, `title`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
