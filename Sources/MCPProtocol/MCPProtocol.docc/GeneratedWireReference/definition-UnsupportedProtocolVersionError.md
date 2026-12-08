# ``MCPProtocol/FrozenWireDefinition/UnsupportedProtocolVersionError``

Returned when the request's protocol version is unknown to the server or unsupported (e.g., a known experimental or draft version the server has chosen not to implement).

> Note: This schema-derived description remains under semantic review.

The error response describes a protocol version the server does not support.

Frozen schema required members: `error`, `jsonrpc`.

Other declared members are optional in the frozen schema: `id`.

The frozen protocol describes HTTP 400 handling; this schema description does not establish a tested transport or release guarantee.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
