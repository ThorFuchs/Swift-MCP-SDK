# ``MCPProtocol/FrozenWireDefinition/GetPromptResult``

The result returned by the server for a `prompts/get` request.

> Note: This schema-derived description remains under semantic review.

The result contains prompt messages and may include a description.

Frozen schema required members: `messages`, `resultType`.

Other declared members are optional in the frozen schema: `_meta`, `description`.

The SDK overlays the complete result type when preparing this definition. Schema validation alone does not establish application or transport success.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
