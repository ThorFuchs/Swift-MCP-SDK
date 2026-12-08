# ``MCPProtocol/FrozenWireDefinition/ElicitRequestFormParams``

The parameters for a request to elicit non-sensitive information from the user via a form in the client.

> Note: This schema-derived description remains under semantic review.

The input specifies a user-facing message and the requested form schema; the form mode can be omitted in this schema.

Frozen schema required members: `message`, `requestedSchema`.

Other declared members are optional in the frozen schema: `mode`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
