# ``MCPProtocol/FrozenWireDefinition/ToolResultContent``

Tool-result content in the user-role conversational flow, associated with a tool use.

> Note: This schema-derived description remains under semantic review.

The content identifies the associated tool use and can include structured content and a tool-level error indicator.

Frozen schema required members: `content`, `toolUseId`, `type`.

Other declared members are optional in the frozen schema: `_meta`, `isError`, `structuredContent`.

The conversational role does not establish that a human personally supplied the result. The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
