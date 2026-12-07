# ``MCPProtocol/FrozenWireDefinition/MetaObject``

Represents the contents of a `_meta` field, which clients and servers use to attach additional metadata to their interactions.

> Note: This schema-derived description remains under semantic review.

The object carries metadata members; the SDK overlay also applies naming and trace-context constraints.

The SDK applies metadata-key and trace-context constraints while preparing applicable schema roots; these checks do not establish caller identity or authorization.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
