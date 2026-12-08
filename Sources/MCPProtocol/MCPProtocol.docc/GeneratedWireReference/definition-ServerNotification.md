# ``MCPProtocol/FrozenWireDefinition/ServerNotification``

The frozen schema defines an `anyOf` union of `CancelledNotification`, `ProgressNotification`, `ResourceListChangedNotification`, `SubscriptionsAcknowledgedNotification`, `ResourceUpdatedNotification`, `PromptListChangedNotification`, `ToolListChangedNotification`, `LoggingMessageNotification`.

> Note: This schema-derived description remains under semantic review.

The union collects the listed server-notification shapes; protocol routing depends on the individual notification.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
