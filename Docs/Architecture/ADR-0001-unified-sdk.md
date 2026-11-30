# ADR 0001 — Unified Swift MCP SDK

Status: maintainer-approved target direction; feasibility and release admission OPEN.
Date: 2026-11-30.

## Decision

Create a third, initially private repository, Swift-MCP-SDK. Preserve the two
original repositories, histories and accepted qualification evidence. Do not
rename or archive either donor during migration. The intended distribution is
one SwiftPM package and one release train, preserving the 19 existing public
library products and adding a production MCPInProcess product (20 planned).
If SwiftPM cannot isolate desktop subprocess dependencies on iOS or a
versioned HTTP graph cannot be admitted, record a distribution-layout decision
before proceeding. A monorepo need not imply a single package manifest.

## Platform contract

- Swift tools 6.4, Swift language mode 6. Qualify with Swift 6.4.2 initially.
- macOS 15+; iOS/iPadOS 18+ for applicable products. No UI-specific floor of 27.
- Ubuntu Linux ARM64 and x86_64, exact LTS and image/toolchain digest to be admitted.
- Upstream packages may have lower declared floors; no dependency needed by a
  supported product may force a higher effective floor.
- STDIO server and client: macOS/Linux only. swift-subprocess 1.0.2 explicitly
  declares iOS 99.0. Do not patch that declaration or claim mobile spawn support.
  Prove resolution and compilation of independent iOS consumers without a
  required subprocess target; conditional dependencies must be tested.
- HTTP server and client: supported-platform target, with foreground/session
  ownership on mobile; no promise of background availability.
- Direct in-process: production capability, not a test-harness alias. No network
  listener or subprocess. Explicit host trust/principal, cancellation,
  backpressure, correlation, terminal response and resource ownership contract.
- HTTP loopback: actual TCP HTTP exchange (JSON and SSE), distinct from direct
  in-process dispatch. Bind loopback by default; no assumption that loopback
  alone authenticates other local apps/processes.

## Four required RC1 deployment profiles

A. Dedicated macOS/Linux server: STDIO or Streamable HTTP, server lifecycle.
B. Remote native client: including iOS/iPadOS, HTTPS and OAuth as applicable.
C. Embedded provider: same process, both direct in-process and actual HTTP
   loopback; all target platforms.
D. Foreground mobile HTTP server: explicit user-controlled session, lifecycle,
   local network permission/authorization, background transition and recovery.
   Real-device evidence; no permanent mobile daemon or guaranteed background SSE.

All four are required for RC1. This is a target contract, not evidence of support.
No new public API is frozen by this ADR. Existing Core and HTTP contracts,
including H3 backend/versioned distribution, H4 actual write suspension and
join, A2.2b.5 HTTP client lifecycle, H5 security/API/DocC and other outstanding
Core audits remain release gates.

## Authority and migration

Donor A remains authoritative for Core and STDIO; Donor B for HTTP until
per-module cutover. The new repository owns scaffold and integration work.
No parallel functional changes to a donor-owned module. Import exact snapshots,
then qualified deltas; separate compatibility edits from byte-identical imports.
A new repository cannot inherit native or CI qualification merely by copying
source. Review final combined graph, source, fixtures and symbols again.

See [donor inventory](../Migration/donor-inventory.json), [preservation policy](../Migration/PRESERVATION.md)
and [roadmap](../Release/ROADMAP.md).
