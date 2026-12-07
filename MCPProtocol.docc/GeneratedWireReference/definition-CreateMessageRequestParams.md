# ``MCPProtocol/FrozenWireDefinition/CreateMessageRequestParams``

Parameters for a `sampling/createMessage` request.

> Note: This schema-derived description remains under semantic review.

The input contains messages and a requested maximum token count; model preferences, system prompt, tool settings and other sampling options are optional.

Frozen schema required members: `maxTokens`, `messages`.

Other declared members are optional in the frozen schema: `includeContext`, `metadata`, `modelPreferences`, `stopSequences`, `systemPrompt`, `temperature`, `toolChoice`, `tools`.

The frozen TypeScript/protocol reference marks this protocol feature deprecated as of 2026-07-28 (SEP-2577); it remains in that specification. This is not a Swift availability annotation or SDK release decision. The frozen JSON Schema requires integer maxTokens, while the pinned TypeScript reference says number; this authority difference remains unresolved. If `tools` or `toolChoice` is provided without declared `sampling.tools` capability, the frozen protocol requires the client to return an error. The client may modify or omit `systemPrompt` and may ignore model preferences; schema validation cannot check capability negotiation.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
