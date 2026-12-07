# ``MCPProtocol/FrozenWireDefinition/SubscriptionsListenResult``

The frozen schema describes this definition: The response to a `subscriptions/listen` request, signalling that the subscription has ended gracefully (for example, during server shutdown).

> Note: This schema-derived description remains under semantic review.

A normal completion response means the subscription stream ended gracefully; an abrupt transport close need not carry one. The SDK also overlays the complete result type.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
