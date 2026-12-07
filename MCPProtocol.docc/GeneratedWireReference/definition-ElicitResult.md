# ``MCPProtocol/FrozenWireDefinition/ElicitResult``

The result returned by the client for an `elicitation/create` request.

> Note: This schema-derived description remains under semantic review.

The client reports an action and may provide form content, subject to the protocol restrictions described below.

Frozen schema required members: `action`.

Other declared members are optional in the frozen schema: `content`.

This definition participates in the SDK’s embedded input-request and response model; schema wording alone does not establish a standalone server-to-client transport request. The frozen schema limits numeric content values to integers, while the TypeScript reference says number. The schema does not enforce the described form/accept-only use of content.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
