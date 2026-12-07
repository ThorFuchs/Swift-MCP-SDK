# ``MCPProtocol/FrozenWireDefinition/NotificationMetaObject``

Extends `MetaObject` with additional notification-specific fields.

> Note: This schema-derived description remains under semantic review.

Notification metadata may carry the subscription identifier and is subject to the SDK metadata overlay.

Other declared members are optional in the frozen schema: `io.modelcontextprotocol/subscriptionId`.

The SDK applies metadata-key and trace-context constraints while preparing applicable schema roots; these checks do not establish caller identity or authorization.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
