# ``MCPProtocol/FrozenWireDefinition/ReadResourceRequestParams``

Parameters for a `resources/read` request.

> Note: This schema-derived description remains under semantic review.

The resource URI is required; the request may also include multi-round-trip retry information.

Frozen schema required members: `_meta`, `uri`.

Other declared members are optional in the frozen schema: `inputResponses`, `requestState`.

Returned request state is attacker-controlled; a schema-valid retry does not establish its integrity or association with the original operation.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
