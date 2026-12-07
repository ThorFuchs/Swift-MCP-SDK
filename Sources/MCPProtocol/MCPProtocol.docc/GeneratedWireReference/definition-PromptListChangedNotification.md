# ``MCPProtocol/FrozenWireDefinition/PromptListChangedNotification``

The frozen schema describes this definition: An optional notification from the server to the client, informing it that the list of prompts it offers has changed.

> Note: This schema-derived description remains under semantic review.

Protocol delivery uses the `promptsListChanged` subscription filter on a subscriptions/listen stream; schema shape alone does not enforce that routing.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
