# ``MCPProtocol/FrozenWireDefinition/ResultMetaObject``

Extends `MetaObject` with additional result-specific fields.

> Note: This schema-derived description remains under semantic review.

The result metadata can carry server implementation information and is subject to the metadata overlay.

Other declared members are optional in the frozen schema: `io.modelcontextprotocol/serverInfo`.

The SDK applies metadata-key and trace-context constraints while preparing applicable schema roots; these checks do not establish caller identity or authorization. Server implementation information is self-reported and is not a verified identity.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
