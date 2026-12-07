# ``MCPProtocol/FrozenWireDefinition/ResourceContents``

The contents of a specific resource or sub-resource.

> Note: This schema-derived description remains under semantic review.

The base resource-content description requires a URI and may carry MIME type and metadata.

Frozen schema required members: `uri`.

Other declared members are optional in the frozen schema: `_meta`, `mimeType`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
