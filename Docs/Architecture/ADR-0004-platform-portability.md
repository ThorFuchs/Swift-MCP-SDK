# ADR 0004 — Minimum platforms, upstream-only distribution and selective Wasm

Status: TARGET DIRECTION ADOPTED; all implementation and admission gates OPEN.
Date: 2026-11-30. Parent 820861a38ff506fc4c9d3701477eb799f324b063.

## Decision

Reinforce ADR 0001: macOS 15+, iOS/iPadOS 18+ for applicable products,
Ubuntu ARM64 and x86_64; Swift tools 6.4/language 6, initial 6.4.2.
A modern compiler/SDK is not a newer minimum deployment OS. All four
native deployment profiles A/B/C/D remain mandatory. Propose Ubuntu
24.04 LTS as first admitted Linux distribution and 26.04 LTS as an
additional lane; exact image and toolchain digests remain OPEN.
Intel Mac admission is not inferred from the existing ARM64 evidence.

Add selective full-language Wasm portability as an explicit design goal.
Start with wasm32-unknown-wasip1, then semantic in-process products where
feasible. Browser hosting is a separate host-adapter feasibility track,
not a native HTTP listener or an admitted WASI command by implication.
Do not add a mandatory fifth native RC1 deployment profile or promise
every module on Wasm. Evaluate W0 feasibility before API freeze; advertise
only individually admitted product/runtime combinations.

Use official version-based upstream dependencies; no required permanent
fork, local patch, branch or revision override in the distributed SDK.
Temporary isolated diagnostic overlays are legitimate evidence with a
separate identity, never a shipping dependency. If resolver/availability
isolation fails, use reviewed package distribution boundaries within the
monorepo; never change the minimum OS to hide the failure.

Keep the canonical protocol, validation and semantic engines. Platform
differences belong at explicit capability/host seams, not divergent wire
semantics, duplicate JSON engines or weakened security/limits. Keep the
20 planned native libraries; internal targets stay internal. Optional
Apple Foundation Models and authorization integration remains separately
availability-gated under ADR 0002/0003.

The H1.4 research line suggests early EOF is not required by the MCP
semantics. Its local-revert tests are not proof for an official upstream
release, all error races or minimum platforms. Resolve the admission
boundary, bounded writes and cancellation/join before HTTP cutover;
no source transplant or dependency pin change authorized here.

See [U00-E audit](../Migration/Audit/PlatformPortability/U00-E-PLATFORM-PORTABILITY.md)
and [platform matrix](../Migration/Audit/PlatformPortability/platform-admission.json).
These bind the roadmap U02/U03/U04/U05/U06/U08 without closing U00-B
preservation or any prior Core/HTTP gate.
