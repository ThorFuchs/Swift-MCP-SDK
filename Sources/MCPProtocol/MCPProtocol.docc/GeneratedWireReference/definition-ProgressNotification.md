# ``MCPProtocol/FrozenWireDefinition/ProgressNotification``

An out-of-band notification used to inform the receiver of a progress update for a long-running request.

> Note: This schema-derived description remains under semantic review.

The notification carries a progress token and current progress; total and message are optional.

Frozen schema required members: `jsonrpc`, `method`, `params`.

The frozen protocol requires progress updates to refer to an active request token, increase between notifications and stop after completion. A single schema validation does not enforce these cross-message rules.

This selects a frozen schema definition. The SDK can compose applicable normative overlays when preparing a validation root. Schema validation is distinct from transport, authorization and application semantics.
