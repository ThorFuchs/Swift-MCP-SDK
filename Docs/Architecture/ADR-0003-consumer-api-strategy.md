# ADR 0003 — Consumer API strategy

Status: WORKING_DIRECTION_ADOPTED; individual API and release admission OPEN.
Date: 2026-11-30.

The maintainer accepted continuation from the U00-D architecture review to
U00-B preservation. Record the reviewed working direction; do not infer
approval of unimplemented signatures or closure of individual review gates.

- Keep 20 planned library products, two internal donor targets and four
  mandatory deployment profiles. Preserve the canonical MCP engines and
  existing module boundaries.
- Teach progressive disclosure: L0 exact protocol/expert APIs, L1 semantic
  Client/Server, L2 typed and scoped composition conveniences in their
  owning modules, L3 optional native platform adapters. Do not introduce
  a mandatory umbrella product or second runtime.
- Prototype actual independent consumer journeys before deciding API
  names, typed declaration/result helpers, bounded discovery, session
  lifetime and advanced backend injection. Preserve raw-fidelity scope,
  explicit trust, cancellation, finite budgets and distinct error outcomes.
- Retain CA01–CA12 as open review gates. Resolve genuine blocking API gaps
  before freeze; additive conveniences may follow. Reconcile H5's
  obsolete typed consumer calls without losing assertions.
- Preserve ADR 0002: MF1/MF2 and AI1/AI2 interface feasibility and identity
  decision before freeze; full optional integration separately admitted.
  Nine skill topics, sixteen initial RC1-accompanying recipe cases and four
  optional cases. No new runtime or dependency implied by the kit.

Authority: [U00-D audit](../Migration/Audit/ConsumerAPI/U00-D-CONSUMER-API-STRATEGY.md)
at a89ccceff067968345962c507aa7a82c220722ea. This ADR does not freeze public Swift signatures, close any
native gate, authorize a transplant or merge, or expand RC1 product scope.
