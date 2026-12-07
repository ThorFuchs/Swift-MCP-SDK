# ``MCPProtocol/FrozenWireDefinition/ResourceListChangedNotification``

An optional notification from the server to the client, informing it that the list of resources it can read from has changed.

> Note: This schema-derived description remains under semantic review.

The notification signals a change to the available resource list.

Frozen schema required members: `jsonrpc`, `method`.

Other declared members are optional in the frozen schema: `params`.

Protocol delivery uses the `resourcesListChanged` subscription filter on a subscriptions/listen stream; schema shape alone does not enforce that routing.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
