# ``MCPProtocol/FrozenWireDefinition/ToolAnnotations``

Additional properties describing a `Tool` to clients.

> Note: This schema-derived description remains under semantic review.

These optional fields are descriptive hints about a tool, including possible side effects and read-only behavior.

Other declared members are optional in the frozen schema: `destructiveHint`, `idempotentHint`, `openWorldHint`, `readOnlyHint`, `title`.

The frozen protocol advises clients not to make tool-use decisions based on annotations from untrusted servers; these fields do not establish authorization or guarantee behavior.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
