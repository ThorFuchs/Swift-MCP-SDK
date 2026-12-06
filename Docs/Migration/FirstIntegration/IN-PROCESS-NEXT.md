# Direct in-process transport: current development status

The maintainer narrowly admitted the corrected `MCPInProcess` development product on 2026-12-06. The implementation uses the canonical Core dispatcher, inspected ingress, bounded event channel, generated per-session origin, and explicit session ownership. One Client per session is the supported topology. The [session contract](IN-PROCESS-SESSION-CONTRACT.md) and [ownership correction evidence](IN-PROCESS-OWNERSHIP-CORRECTIONS.md) describe the behavior and exact test subjects.

The earlier [package-scoped seam receipt](DIRECT-EVENT-RESULTS.md) is historical evidence for that seam, not a qualification of the public session or an assertion about the current HTTP build. Product admission does not freeze the API or admit the dependency graph, platform runtime, full conformance, or release. See the [product readiness matrix](../../Release/PRODUCT-READINESS.md) for current scope and outstanding gates.
