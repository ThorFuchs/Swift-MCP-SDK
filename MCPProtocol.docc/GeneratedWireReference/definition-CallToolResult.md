# ``MCPProtocol/FrozenWireDefinition/CallToolResult``

The result returned by the server for a `tools/call` request.

> Note: This schema-derived description remains under semantic review.

The result carries content and can also carry structured content or a tool-level error indicator.

Frozen schema required members: `content`, `resultType`.

Other declared members are optional in the frozen schema: `_meta`, `isError`, `structuredContent`.

The SDK overlays the complete result type when preparing this definition. Schema validation alone does not establish application or transport success. A tool-level error can be carried in a completed result; a JSON-RPC result is not proof that the tool operation succeeded.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
