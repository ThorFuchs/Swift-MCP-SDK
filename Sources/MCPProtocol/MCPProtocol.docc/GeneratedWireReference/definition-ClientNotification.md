# ``MCPProtocol/FrozenWireDefinition/ClientNotification``

This notification is sent by the client to indicate that it is cancelling a request it previously issued.

> Note: This schema-derived description remains under semantic review.

The schema fixes the method to `notifications/cancelled` and requires its cancellation parameters.

Frozen schema required members: `jsonrpc`, `method`, `params`.

The protocol generally describes client-to-server cancellation; on stdio the server also sends this notification solely to terminate the stream opened by a subscriptions/listen request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
