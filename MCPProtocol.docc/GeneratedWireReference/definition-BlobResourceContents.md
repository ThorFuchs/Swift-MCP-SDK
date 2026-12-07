# ``MCPProtocol/FrozenWireDefinition/BlobResourceContents``

Resource contents with required `blob` and `uri` fields and optional MIME type and metadata.

> Note: This schema-derived description remains under semantic review.

The resource is identified by its URI; `blob` carries the encoded binary representation rather than text content.

Frozen schema required members: `blob`, `uri`.

Other declared members are optional in the frozen schema: `_meta`, `mimeType`.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
