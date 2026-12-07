# ``MCPProtocol/FrozenWireDefinition/Root``

Represents a root directory or file that the server can operate on.

> Note: This schema-derived description remains under semantic review.

The root identifies a file or directory by URI and can include a name and metadata.

Frozen schema required members: `uri`.

Other declared members are optional in the frozen schema: `_meta`, `name`.

A schema-valid root does not grant filesystem access. The SDK applies a `file://` URI overlay when preparing a root. The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision. A URI-shaped value and the SDK overlay do not verify filesystem ownership, access rights or the existence of the referenced path.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
