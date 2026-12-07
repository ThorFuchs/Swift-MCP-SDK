# ``MCPProtocol/FrozenWireDefinition/AudioContent``

An audio content object whose schema requires data, a MIME type and the `audio` type.

The field description specifies base64-encoded data, but the schema itself requires only that the data field is a string and does not establish base64 validity.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
