# ``MCPProtocol/FrozenWireDefinition/DiscoverRequest``

A request from the client asking the server to advertise its supported protocol versions, capabilities, and other metadata.

> Note: This schema-derived description remains under semantic review.

The request uses `server/discover` to ask for supported versions and server capabilities.

Frozen schema required members: `id`, `jsonrpc`, `method`, `params`.

The frozen protocol describes server implementation as required and client use as optional; development or release admission is a separate decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
