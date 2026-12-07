# ``MCPProtocol/FrozenWireDefinition/ImageContent``

An image provided to or from an LLM.

> Note: This schema-derived description remains under semantic review.

The image content includes a MIME type and data string and uses the `image` content discriminator.

Frozen schema required members: `data`, `mimeType`, `type`.

Other declared members are optional in the frozen schema: `_meta`, `annotations`.

The frozen schema describes the data as base64 and marks it with format `byte`; the annotation alone does not establish that the SDK validator checks base64 encoding.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
