# ``MCPProtocol/FrozenWireDefinition/CancelledNotification``

The frozen shape for a `notifications/cancelled` notification; its receipt does not itself establish that work has joined.

The protocol generally describes client-to-server cancellation; on stdio the server also sends this notification solely to terminate the stream opened by a subscriptions/listen request. Receipt does not establish that work has joined.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
