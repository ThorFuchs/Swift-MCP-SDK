# Understanding the Swift MCP SDK Wire Model

Choose the SDK's exact JSON and schema APIs according to the boundary you need to check.

## Authority and JSON values

The wire model is based on the frozen MCP 2026-07-28 references and bundled schema. The SDK keeps JSON in Swift-JSON's `JSON` value model; ``WireCodec`` parses and writes that model with explicit `JSONLimits` and returns operation reports. It does not negotiate a protocol version or supply a cumulative request account for the host.

``ScalarText`` compares exact UTF-8 bytes without Unicode normalization. Its use is appropriate for protocol identities where canonically equivalent spellings must remain distinct:

```swift
let composed = ScalarText("\u{e9}")
let decomposed = ScalarText("e\u{301}")
precondition(composed != decomposed)
```

``RequestID`` stores scalar-exact strings or JSON numbers. Its validating initializer enforces the string byte limit and mathematical integrality; direct enum cases leave those invariants with the caller. The frozen JSON Schema's `RequestId` permits a string or integer, whereas the frozen TypeScript reference says `string | number`. That authority difference remains a separate decision and is not settled by this Swift API description.

## Definitions and projections

``FrozenWireSchema`` verifies the pinned schema bytes. Parse the document and select a ``FrozenWireDefinition`` to prepare a ``FrozenWireRoot``. Root preparation includes the selected definition's reachable dependencies and applicable SDK normative overlays. ``WireDefinitionPlan`` compiles that root and reports work separately for compilation and validation.

``WireShape`` tags a definition; ``WireShapes`` supplies the SDK's tags, and ``MCPWire`` names definition-specific ``WireProjection`` aliases. A plan creates a projection only after the selected shape matches and validation succeeds. Ordinary schema invalidity yields nil; operational failures throw. The projection retains the checked JSON value and permitted unknown members.

Schema validation is one boundary. It does not by itself establish identity, authorization, transport direction, delivery, application effects, or the lifetime of an owning task. The host still supplies finite limits and accounts reported work at its own boundary.

## Envelopes and errors

``EnvelopeProjection`` recognizes the server-facing envelope and cancellation form before method-specific schema validation. ``WireMethod`` is the SDK's fixed inventory and labels; its leg values are not a general transport-direction guarantee. ``WireFailure`` identifies local wire-model failures, while ``ErrorEnvelope`` constructs JSON-RPC error values using bounded encoding.

Use the narrowest boundary that answers the question: ``WireCodec`` for JSON bytes, ``EnvelopeProjection`` for supported server-side envelope fields, and a definition plan and projection when a particular frozen schema shape must be checked. Server dispatch, identity and transport integration remain separate SDK responsibilities.
