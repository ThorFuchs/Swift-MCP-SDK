# ``MCPProtocol/FrozenWireDefinition/RequestId``

The frozen JSON Schema shape for a request identifier: a string or integer.

The frozen TypeScript reference says `string | number`, while the frozen JSON Schema selects string or integer. This authority difference is not resolved here. Swift ``MCPProtocol/RequestID`` has its separately documented validating initializer and direct-case responsibilities.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
