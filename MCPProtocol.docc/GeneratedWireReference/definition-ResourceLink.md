# ``MCPProtocol/FrozenWireDefinition/ResourceLink``

A resource that the server is capable of reading, included in a prompt or tool call result.

> Note: This schema-derived description remains under semantic review.

The link carries a name, URI and `resource_link` discriminator, with optional presentation metadata.

Frozen schema required members: `name`, `type`, `uri`.

Other declared members are optional in the frozen schema: `_meta`, `annotations`, `description`, `icons`, `mimeType`, `size`, `title`.

A linked resource need not appear in resources/list; the schema description does not grant the current principal access.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
