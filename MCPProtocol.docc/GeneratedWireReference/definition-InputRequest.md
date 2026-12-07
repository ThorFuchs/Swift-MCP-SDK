# ``MCPProtocol/FrozenWireDefinition/InputRequest``

The frozen schema defines an `anyOf` union of `CreateMessageRequest`, `ListRootsRequest`, `ElicitRequest`.

> Note: This schema-derived description remains under semantic review.

The union selects an elicitation, sampling or roots input request within a multi-round-trip interaction.

This definition participates in the SDK’s embedded input-request and response model; schema wording alone does not establish a standalone server-to-client transport request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
