# ``MCPProtocol/FrozenWireDefinition/SubscriptionsListenResultResponse``

A successful response from the server for a `subscriptions/listen` request, sent when the server tears the subscription down gracefully.

> Note: This schema-derived description remains under semantic review.

The JSON-RPC result envelope carries the listen result and the original request ID.

Frozen schema required members: `id`, `jsonrpc`, `result`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
