# ``MCPProtocol/FrozenWireDefinition/SubscriptionFilter``

The set of notification types a client may opt in to on a `subscriptions/listen` request.

> Note: This schema-derived description remains under semantic review.

The optional fields select tools, prompts or resources list changes and individual resource URIs.

Other declared members are optional in the frozen schema: `promptsListChanged`, `resourceSubscriptions`, `resourcesListChanged`, `toolsListChanged`.

The protocol makes notification categories opt-in; the server must not send categories the client did not request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
