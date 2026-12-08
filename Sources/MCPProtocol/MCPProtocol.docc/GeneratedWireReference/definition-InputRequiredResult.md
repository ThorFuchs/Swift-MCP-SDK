# ``MCPProtocol/FrozenWireDefinition/InputRequiredResult``

An InputRequiredResult sent by the server to indicate that additional input is needed before the request can be completed.

> Note: This schema-derived description remains under semantic review.

The result can carry a map of input requests, opaque request state, or both for a subsequent retry.

Frozen schema required members: `resultType`.

Other declared members are optional in the frozen schema: `_meta`, `inputRequests`, `requestState`.

The SDK overlay requires at least one of inputRequests or requestState; both may be present. The root also requires the input_required result type. The client treats `requestState` as opaque and echoes it only for the corresponding retry. The server treats returned state as attacker-controlled and, when it affects authorization, access or business logic, the frozen protocol requires integrity protection subject to its stated exception.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
