# ``MCPProtocol/FrozenWireDefinition/InputResponseRequestParams``

Input-response request parameters with required `_meta` and optional input responses and request state.

> Note: This schema-derived description remains under semantic review.

The request metadata is required; input responses and opaque request state can accompany a retry.

Frozen schema required members: `_meta`.

Other declared members are optional in the frozen schema: `inputResponses`, `requestState`.

The client echoes opaque request state only for the corresponding retry. Schema validation cannot establish state integrity, replay prevention or association with the original request.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
