# ``MCPProtocol/FrozenWireDefinition/SubscriptionsListenRequest``

Sent from the client to open a long-lived channel for receiving notifications outside the context of a specific request.

> Note: This schema-derived description remains under semantic review.

The request uses `subscriptions/listen` with an ID and notification filter.

Frozen schema required members: `id`, `jsonrpc`, `method`, `params`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
