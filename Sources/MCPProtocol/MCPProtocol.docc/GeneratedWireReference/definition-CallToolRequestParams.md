# ``MCPProtocol/FrozenWireDefinition/CallToolRequestParams``

Parameters for a `tools/call` request.

> Note: This schema-derived description remains under semantic review.

The tool name identifies the operation; arguments and retry information are optional in addition to the required request metadata.

Frozen schema required members: `_meta`, `name`.

Other declared members are optional in the frozen schema: `arguments`, `inputResponses`, `requestState`.

Returned request state is attacker-controlled; a schema-valid retry does not establish its integrity or association with the original operation.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
