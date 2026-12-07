# ``MCPProtocol/FrozenWireDefinition/TitledMultiSelectEnumSchema``

Schema for multiple-selection enumeration with display titles for each option.

> Note: This schema-derived description remains under semantic review.

The array input describes multiple selectable values using titled options and can specify selection bounds.

Frozen schema required members: `items`, `type`.

Other declared members are optional in the frozen schema: `default`, `description`, `maxItems`, `minItems`, `title`.

The frozen JSON Schema uses integer minItems and maxItems while the pinned TypeScript reference says number; this authority difference remains unresolved.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
