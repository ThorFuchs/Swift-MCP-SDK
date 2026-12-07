# ADR 0002 — Application integration and Developer Experience

Status: ACCEPTED_DIRECTION_AND_SCOPE (maintainer decision 2026-11-30).
Implementation, native qualification, API freeze and release admission remain OPEN.

## Decision

Adopt U00-C's application integration and Developer Experience planes.
The [source audit](../Migration/Audit/ApplicationIntegration/U00-C-APPLICATION-DEVELOPER-EXPERIENCE.md),
[integration map](../Migration/Audit/ApplicationIntegration/integration-map.json)
and [kit plan](../Migration/Audit/ApplicationIntegration/developer-kit-plan.json)
at the reviewed commit 81b76659c715ffd0877ad9fdbce5a94bcbc01a52 remain immutable historical design evidence.
This ADR resolves their proposed product direction, not their execution status.

- Retain the 20 planned SDK libraries and all four mandatory RC1 deployment
  profiles from ADR 0001. The protocol-facing surface and portable
  application-facing surface share one canonical implementation.
- Adopt a version-aware Developer Kit with nine planned skill topics and
  20 recipe cases: DK-R01 through DK-R16 are the initial RC1-accompanying
  scope; DK-R17 through DK-R20 require optional adapter admission.
  Kit version and release are independent of the SDK version. Both
  require their own acceptance evidence and explicit publication approval.
- The proposed MCPFoundationModels and MCPAppleAuthorization products
  remain optional integration candidates. Prefer opt-in targets inside
  the monorepo if actual versioned consumer resolution, build, link and
  platform availability prove isolation. Separate distribution is a
  fallback, not permission to raise portable floors.
- Retain the pre-freeze MF1/MF2 minimal public API feasibility probes,
  AI1/AI2 interface feasibility probes and identity-boundary decision.
  Full JF/MF/AI delivery, including live model use and a real Apple identity
  broker deployment, is not silently added to portable RC1.
- All 16 initial kit recipes require real version-bound public API examples,
  applicable Debug/Release and real mobile evidence, negative controls,
  separate host discovery/install/use evidence and reproducible artifacts.
  No kit publication from documentation or synthetic source claims alone.
- No new runtime dependencies, framework imports, hidden authorization,
  automatic tool execution, installation or global settings changes from
  the Developer Kit. Runtime MCPSkills is a separate protocol extension.

## Consequences

U00-D audits application-facing abstractions from actual consumer journeys,
with existing public APIs as the baseline. It may propose additive
conveniences and necessary pre-freeze corrections, but must not introduce a
second client/server engine, new public products, or dependency drift merely
to shorten snippets. No donor ownership change, backup completion, merge,
tag or release is authorized by this ADR.
