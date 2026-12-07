# ``MCPProtocol/FrozenWireDefinition/Root``

The frozen schema describes this definition: Represents a root directory or file that the server can operate on.

> Note: This schema-derived description remains under semantic review.

A schema-valid root does not grant filesystem access. The SDK applies a `file://` URI overlay when preparing a root. The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
