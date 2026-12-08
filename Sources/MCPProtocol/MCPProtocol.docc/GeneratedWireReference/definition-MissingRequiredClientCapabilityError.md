# ``MCPProtocol/FrozenWireDefinition/MissingRequiredClientCapabilityError``

Returned when processing a request requires a capability the client did not declare in `clientCapabilities`.

> Note: This schema-derived description remains under semantic review.

The error response describes a required client capability that was not declared.

Frozen schema required members: `error`, `jsonrpc`.

Other declared members are optional in the frozen schema: `id`.

The frozen protocol describes HTTP 400 handling; this schema description does not establish a tested transport or release guarantee.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
