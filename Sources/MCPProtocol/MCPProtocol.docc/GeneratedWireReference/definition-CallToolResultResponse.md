# ``MCPProtocol/FrozenWireDefinition/CallToolResultResponse``

The frozen JSON-RPC result response to a `tools/call` request; its result can be a tool result or an input-required result.

A JSON-RPC result response does not imply that tool execution succeeded; the tool result can itself report an error.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
