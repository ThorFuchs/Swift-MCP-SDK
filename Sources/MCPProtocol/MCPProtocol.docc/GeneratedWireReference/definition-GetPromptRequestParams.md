# ``MCPProtocol/FrozenWireDefinition/GetPromptRequestParams``

Parameters for a `prompts/get` request.

> Note: This schema-derived description remains under semantic review.

The prompt name is required; arguments and multi-round-trip retry information may be included.

Frozen schema required members: `_meta`, `name`.

Other declared members are optional in the frozen schema: `arguments`, `inputResponses`, `requestState`.

Returned request state is attacker-controlled; a schema-valid retry does not establish its integrity or association with the original operation.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
