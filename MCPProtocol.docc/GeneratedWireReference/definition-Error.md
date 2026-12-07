# ``MCPProtocol/FrozenWireDefinition/Error``

An error object requiring an integer code and message, with optional sender-defined data.

> Note: This schema-derived description remains under semantic review.

The optional data member can carry additional error details defined by the sender.

Frozen schema required members: `code`, `message`.

Other declared members are optional in the frozen schema: `data`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
