# ``MCPProtocol/FrozenWireDefinition/JSONRPCResponse``

The frozen schema defines an `anyOf` union of JSON-RPC result-response and error-response shapes.

> Note: This schema-derived description remains under semantic review.

The raw `anyOf` schema does not by itself establish exclusive result and error fields; protocol rules are separate.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
