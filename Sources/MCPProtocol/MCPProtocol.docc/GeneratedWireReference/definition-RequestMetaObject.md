# ``MCPProtocol/FrozenWireDefinition/RequestMetaObject``

Extends `MetaObject` with additional request-specific fields.

> Note: This schema-derived description remains under semantic review.

The frozen schema requires per-request protocol version and client capabilities; implementation information and progress metadata are optional.

Frozen schema required members: `io.modelcontextprotocol/clientCapabilities`, `io.modelcontextprotocol/protocolVersion`.

Other declared members are optional in the frozen schema: `io.modelcontextprotocol/clientInfo`, `io.modelcontextprotocol/logLevel`, `progressToken`.

The SDK applies metadata-key and trace-context constraints while preparing applicable schema roots; these checks do not establish caller identity or authorization. Client implementation information is self-reported and is not an authenticated principal. The protocol declares capabilities per request; the schema does not enforce cross-request behavior.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
