# ``MCPProtocol/FrozenWireDefinition/ProgressToken``

A token used to associate progress notifications with a request; the frozen JSON Schema permits a string or integer.

> Note: This schema-derived description remains under semantic review.

A caller supplies this token in request metadata to correlate later progress updates.

The frozen TypeScript reference says string or number. This schema-authority discrepancy requires a separate owner decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
