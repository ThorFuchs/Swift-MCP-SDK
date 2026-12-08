# ``MCPProtocol/FrozenWireDefinition/LegacyTitledEnumSchema``

A legacy single-selection schema that uses enumNames for display names.

> Note: This schema-derived description remains under semantic review.

The string input uses `enum` values and can include the legacy `enumNames` display-name list.

Frozen schema required members: `enum`, `type`.

Other declared members are optional in the frozen schema: `default`, `description`, `enumNames`, `title`.

The schema description points to TitledSingleSelectEnumSchema as the successor.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
