# ``MCPProtocol/FrozenWireDefinition/ServerResult``

The frozen schema defines an `anyOf` union of `Result`, `InputRequiredResult`, `DiscoverResult`, `ListResourcesResult`, `ListResourceTemplatesResult`, `ReadResourceResult`, `SubscriptionsListenResult`, `ListPromptsResult`, `GetPromptResult`, `ListToolsResult`, `CallToolResult`, `CompleteResult`.

> Note: This schema-derived description remains under semantic review.

The union collects common and method-specific result shapes; the broad common-result arm matters when validating it.

The union includes the broad Result arm. Passing it does not prove a method-specific result is valid; use the relevant method definition and applicable overlay.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
