# ``MCPProtocol/FrozenWireDefinition/ResultType``

The frozen schema defines an open string describing a result type.

> Note: This schema-derived description remains under semantic review.

The type identifies how to interpret a result; the frozen raw schema does not restrict it to a closed enumeration.

The raw schema is an open string, though the SDK applies constants to particular result definitions. A complete tool result can still report a tool-level error.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
