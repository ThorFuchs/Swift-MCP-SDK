# ``MCPProtocol/FrozenWireDefinition/ProgressNotificationParams``

Parameters for a `notifications/progress` notification.

> Note: This schema-derived description remains under semantic review.

The token associates the update with a request; progress is required and total and message may be supplied.

Frozen schema required members: `progress`, `progressToken`.

Other declared members are optional in the frozen schema: `_meta`, `message`, `total`.

The frozen protocol permits fractional progress and total values and requires progress to increase across notifications; schema validation of one object does not establish the sequence.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
