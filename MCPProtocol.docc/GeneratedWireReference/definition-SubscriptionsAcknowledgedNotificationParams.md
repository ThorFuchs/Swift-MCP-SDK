# ``MCPProtocol/FrozenWireDefinition/SubscriptionsAcknowledgedNotificationParams``

Parameters for a `notifications/subscriptions/acknowledged` notification.

> Note: This schema-derived description remains under semantic review.

The required notifications filter identifies the subset the server agreed to honor.

Frozen schema required members: `notifications`.

Other declared members are optional in the frozen schema: `_meta`.

The frozen protocol describes the filter as the subset the server agreed to honor; schema validation cannot compare it with an earlier request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
