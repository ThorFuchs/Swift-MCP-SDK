# ``MCPProtocol/FrozenWireDefinition/SubscriptionsListenResultMetaObject``

Extends `ResultMetaObject` with the subscription-stream identifier carried by a `SubscriptionsListenResult`.

> Note: This schema-derived description remains under semantic review.

The metadata requires the subscription identifier and may include server implementation information.

Frozen schema required members: `io.modelcontextprotocol/subscriptionId`.

Other declared members are optional in the frozen schema: `io.modelcontextprotocol/serverInfo`.

The SDK applies metadata-key and trace-context constraints while preparing applicable schema roots; these checks do not establish caller identity or authorization.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
