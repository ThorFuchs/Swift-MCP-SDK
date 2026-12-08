# ``MCPProtocol/FrozenWireDefinition/JSONObject``

A frozen-schema object whose member values use the frozen `JSONValue` definition.

> Note: This schema-derived description remains under semantic review.

Each member value is recursively constrained by the frozen `JSONValue` definition.

This definition refers recursively to the frozen JSONValue schema, which excludes null and noninteger numbers supported by the broader Swift-JSON value model and TypeScript authority.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
