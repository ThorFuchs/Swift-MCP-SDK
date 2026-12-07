# ``MCPProtocol/FrozenWireDefinition/HeaderMismatchError``

Returned when a server rejects a request because the values in the HTTP headers do not match the corresponding values in the request body, or because required headers are missing or malformed.

> Note: This schema-derived description remains under semantic review.

This JSON-RPC error response describes a mismatch between required HTTP header information and request-body values.

Frozen schema required members: `error`, `jsonrpc`.

Other declared members are optional in the frozen schema: `id`.

The frozen protocol describes HTTP 400 handling; this schema description does not establish a tested transport or release guarantee.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
