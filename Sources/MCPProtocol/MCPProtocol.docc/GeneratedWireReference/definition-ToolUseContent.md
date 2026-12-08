# ``MCPProtocol/FrozenWireDefinition/ToolUseContent``

A request from the assistant to call a tool.

> Note: This schema-derived description remains under semantic review.

The content supplies a tool-use ID, name and input using the `tool_use` discriminator.

Frozen schema required members: `id`, `input`, `name`, `type`.

Other declared members are optional in the frozen schema: `_meta`.

The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
