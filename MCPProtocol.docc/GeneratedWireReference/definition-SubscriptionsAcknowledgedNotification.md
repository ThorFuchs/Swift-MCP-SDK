# ``MCPProtocol/FrozenWireDefinition/SubscriptionsAcknowledgedNotification``

Sent by the server to acknowledge that a `subscriptions/listen` subscription has been established and to report which notification types it agreed to honor.

> Note: This schema-derived description remains under semantic review.

The acknowledgement carries the server-accepted notification filter; the protocol requires identifying subscription metadata.

Frozen schema required members: `jsonrpc`, `method`, `params`.

The protocol describes this as the first event carrying the subscription ID, before other notifications for that subscription. On stdio, acknowledgement ordering applies per subscription ID; messages for other subscriptions can interleave.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
