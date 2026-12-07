# ``MCPProtocol/FrozenWireDefinition/SubscriptionFilter``

The frozen schema describes this definition: The set of notification types a client may opt in to on a `subscriptions/listen` request.

> Note: This schema-derived description remains under semantic review.

The protocol makes notification categories opt-in; the server must not send categories the client did not request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
