# SEC04 convergence — 2026-12-10

> Historical SEC04-A record: the successor SEC04-B activation is described in [SEC04-B-ACTIVATION.md](SEC04-B-ACTIVATION.md). The statements below describe the predecessor only. The active v3 plan and launcher supersede the old v2 execution instructions; use the successor runbook for the new source. No shipping admission.

**MANIFESTS_APPLIED / RESOLUTION_NOT_RUN / SECURITY_HOLD.**
Base `e4bc84b13162a82ca6c01cb5bd53ee2012e05ed9`, tree `e0e241a435995222107a08205c52f6c184397e81`: IC04 Swift-JSON 1.11.0 and IC06 Apple public-seam source candidate. This is the previously authorized SEC04-A *partial graph experiment* (not shipping admission), now applied to the new source. Three manifests with exactly four prior substitutions: Crypto from 5.2.0 in root, Conformance SwiftFixture and ExampleStdioServer; Extras from 1.35.4 in root. Readback comparison against the original SEC04-A applied manifest bytes after the IC04 Swift-JSON change matched all three. No production source, root products/platforms or lockfiles changed here. The six baseline locks still contain old Crypto/Extras and **are intentionally not yet resolved for these manifests**. Do not build until native resolution and review complete.

- Historical [SEC04-A](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/9b543fe878712875b73d4e5ed21921aa13e55279/Docs/Release/Proposals/SEC04-SHIPPING-GRAPH-CLOSURE.md) and [PR #46 recovery](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/46) are preserved, not reclassified or overwritten. Original Run 001 root/fixture resolution and local identity HOLD are separate evidence on the older graph.
- [Converged plan](SEC04-CONVERGED-GRAPH-PLAN.json) binds the exact six lock preimages from PR #55 and approved pin states. Every package retains Swift-JSON 1.11.0 revision 0ae4bd6cecc8760c93e21b956847abe547c75cd6.
- Root, Conformance SwiftFixture, HTTPServer and InProcessClient intend exactly Crypto 5.2.0 and Extras 1.35.4 (27 each); StdioServer and StdioFixture intend exactly Crypto 5.2.0 (13 each). Retain historical Collections/Async Algorithms differences for this diagnostic. If SwiftPM returns a different inventory, stop and retain the actual outcome. Do not quietly copy 27-pin locks, prune or refresh other versions.
- The IC06 Apple and MF packages are separate qualification-only package roots without checked-in locks; no native evidence implied by this six-lock experiment.

## Current upstream refresh

Official release and tag objects re-read 2026-12-10:
| Upstream | Official version | Commit | Disposition |
|---|---|---|---|
| [Swift Crypto](https://github.com/apple/swift-crypto/releases/tag/5.2.0) | 5.2.0 | b0b1963823fe828065ef49c09c8c9489f43cf7be | Authorized partial experiment; separate vendored native component HOLD |
| [SwiftNIO Extras](https://github.com/apple/swift-nio-extras/releases/tag/1.35.4) | 1.35.4 | 4534b6f4cbe78fb0948613f9c141c7f2542e5664 | Authorized partial experiment |
| [SwiftNIO SSL](https://github.com/apple/swift-nio-ssl/releases/tag/2.38.1) | 2.38.1 | ed3f2e75492a4a9349119cfab0a9d3d8121b18f2 | New official candidate, not applied |
| [Swift Certificates](https://github.com/apple/swift-certificates/releases/tag/1.22.0) | 1.22.0 | 64101f4859486cba9480e325a1faeac9343a1300 | Review required; not applied |

### BoringSSL split: materially improved upstream situation, not clearance

NIOSSL 2.38.1 was published 2026-12-09 11:17:24 UTC. Its manifest blob ede7df4bf341a87d5762c1ab8f7723ae4f0a8375 and vendored hash.txt blob 2a6f78f06d10d464559ac4a6e8a153fd0edfd40e independently identify f4fa657fc07c4a3741fc0bfd03905d7c84d147af. The official Google BoringSSL mirror compare [fix to vendor](https://github.com/google/boringssl/compare/9b639f5b3b086508c03f6a4a1792e4a6043777ac...f4fa657fc07c4a3741fc0bfd03905d7c84d147af) returns ahead 249 / behind 0 / merge-base exact fix 9b639f5b3b086508c03f6a4a1792e4a6043777ac. Relevant vendored file blob changed from 5a735c707bae682167d9af343d45d308aae0c5d6 (2.37.8) to c248ba5580ddc965cfbf256297136bfd57b2e2fe (2.38.1). This is source-level upstream ancestry evidence for a candidate, not an actual linked artifact, mapped regression, security-owner or release decision. No causality inferred from the prior operator-reported upstream report.

The new official release permits an upstream-only direction. Prepared [one-manifest NIOSSL candidate patch](SEC04-B-NIOSSL-2.38.1-CANDIDATE.patch), bound to SEC04-A root manifest blob 2e7c08c82ee189fad51c75801d35254798536d8d: raise floor from 2.37.2 to 2.38.1. **PREPARED_NOT_APPLIED / MAINTAINER_DECISION** for a separate experiment. Expected NIOSSL pin change from 2.37.6 revision 15e0b9e495786807272dd4891fa4bac76aa43034 to 2.38.1 revision ed3f2e75492a4a9349119cfab0a9d3d8121b18f2 in the 27-pin graphs only; no automatic change to another pin. Manifest source requirements compatible at declaration level: NIOSSL 2.38.1 tools 6.2, NIO from 2.98.0 (locked 2.105.2), Certificates from 1.19.4; Hummingbird 2.29.0 from SSL 2.37.2, AHC 1.35.0 from 2.30.0, Extras 1.35.4 from 2.34.0. Actual resolver/link/platform/runtime evidence remains open.

Crypto 5.2.0 independently vendors BoringSSL 0226f30467f540a3f62ef48d453f93927da199b6; compare [fix to Crypto vendor](https://github.com/google/boringssl/compare/9b639f5b3b086508c03f6a4a1792e4a6043777ac...0226f30467f540a3f62ef48d453f93927da199b6) returns behind 1344 / ahead 0 / merge-base Crypto vendor. Crypto applicability and remediation remain HOLD; no inference that the NIOSSL update fixes both independently vendored components. Existing official-only policy remains; no fork, risk acceptance or verification weakening. Certificates 1.22.0 is a descendant of 1.21.2 (ahead 6, behind 0) and includes additional signature changes; do not infer security applicability or pin floor from ancestry. Review before any extra version change. No exhaustive refreshed 27-package vulnerability/NOTICE/SBOM review has run.

## Actual scoped checks and native handoff

The corrected local graph/workspace identity uses graph manifest name Swift-MCP-SDK, workspace packageRef.name = actual checkout basename and exact filesystem path. The pure sec04_contract.py Git blob 47941ae7d86a274b45565a4b6b6a68d9acad8a6d / SHA-256 065e1ac665bd92bf905f17a7331846e49c93d5f77e7d691db86814ec50aae482 was actually executed in Python 3.13.5 Linux: SEC04_CONVERGENCE_CONTROLS=19 PASS. Synthetic pin, path and local identity controls, not actual SwiftPM resolution. Historical helper correction is independent of historical Run 001 re-audit.

New launcher Tools/Qualification/Security/resolve_sec04_converged.py derives from the exact PR #46 launcher, reuses pinned RemoteLinux helpers, checks the immutable plan and helper identities, adds explicit host window, persistent atomic checkpoints and exact before/after lock hashes, actual graph/workspace/checkout verification. 10 GiB entry for resolution only; 4 GiB live guard unchanged. All six locks are resolved in an isolated detached worktree, preserving actual before/after bytes. No heavy build or qualification runs. Full launcher/native preflight/execute NOT_RUN here. No background or remote action initiated.

Preflight must use the exact candidate commit/tree, not an arbitrary branch head. Run from a fresh detached checkout of the reviewed source in an authorized Ubuntu 24.04 x86_64 Swift 6.4.2 environment:
```bash
python3 -B Tools/Qualification/Security/resolve_sec04_converged.py --self-test
python3 -B Tools/Qualification/Security/resolve_sec04_converged.py \
  --sdk "$SDK" --run-dir "$RUN" --commit "$COMMIT" --tree "$TREE"
```
Only after preflight and explicit exclusive host reservation, add `--execute --host-window-confirmed`. Return terminal summary, all before/after lock bytes and receipts for review, not merely a successful SwiftPM message. Do not reset source or old evidence, auto-resolve any further graph, commit generated locks without review, or run the historical P05 launchers against this changed candidate. A successful result remains RESOLUTION_ONLY_PENDING_REVIEW and security HOLD. No main merge, CI dispatch, SDK release or additional dependency admission authorized.
