# ``MCPProtocol/FrozenWireDefinition/LoggingMessageNotification``

JSONRPCNotification of a log message passed from server to client.

> Note: This schema-derived description remains under semantic review.

The message notification includes a logging level and data in its parameters.

Frozen schema required members: `jsonrpc`, `method`, `params`.

The protocol requires the client to opt in via the request metadata log level. The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
