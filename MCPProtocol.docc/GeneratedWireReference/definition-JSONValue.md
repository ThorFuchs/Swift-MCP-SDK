# ``MCPProtocol/FrozenWireDefinition/JSONValue``

The frozen schema defines an `anyOf` union of `JSONObject`, `array`, `string/integer/boolean`.

> Note: This schema-derived description remains under semantic review.

The frozen union describes objects, arrays, strings, integers and Booleans with the recursive limitations below.

This frozen JSON Schema union excludes JSON null and noninteger numbers, while the broader Swift-JSON value model and TypeScript authority support them. The authority discrepancy requires a separate owner decision.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
