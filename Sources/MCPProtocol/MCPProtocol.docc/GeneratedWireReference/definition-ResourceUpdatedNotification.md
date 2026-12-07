# ``MCPProtocol/FrozenWireDefinition/ResourceUpdatedNotification``

The frozen schema describes this definition: A notification from the server to the client, informing it that a resource has changed and may need to be read again.

> Note: This schema-derived description remains under semantic review.

Protocol delivery uses the `resourceSubscriptions` subscription filter on a subscriptions/listen stream; schema shape alone does not enforce that routing.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
