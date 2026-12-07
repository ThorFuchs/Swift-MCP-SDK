# ``MCPProtocol/FrozenWireDefinition/ResourceUpdatedNotification``

A notification from the server to the client, informing it that a resource has changed and may need to be read again.

> Note: This schema-derived description remains under semantic review.

The notification identifies a changed resource in its parameters.

Frozen schema required members: `jsonrpc`, `method`, `params`.

Protocol delivery uses the `resourceSubscriptions` subscription filter on a subscriptions/listen stream; schema shape alone does not enforce that routing.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
