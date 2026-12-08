# SEC04 — Security and Shipping Graph Closure

Status: **PREPARED_NOT_APPLIED / MAINTAINER_DECISION / SECURITY_ADMISSION_HOLD**.
Wave 1 #23, S02-T07 and S09-T04; supplement the existing
RC1-SECURITY-CLOSURE.md and RC1-LINUX-SECURITY-CONVERGENCE.md.
No active manifest, lock, production source or workflow change.

## Exact base

Planning base `cd5ee57592d39f86972c7037f5c443206e9f256b`, tree `be92625084763c72ac441f68d45e741771af13f7`, the evidence-only
successor of SDK `afffa4d49336f72a2742b522d6ef98f88b662010`
(26 functions / 38 cases per configuration, 76 native Linux x86_64
Debug/Release executions ACCEPT_SCOPED). Includes the SQLite
correction and loopback feature; PR #30's separate LNX01 test-only
and tooling delta is not integrated in this base. Preserve all prior
admissions and RED/HOLD records. This is not the final integration
tree. No main, PR #22/#29/#30 or donor changes.

## 2026-12-08 targeted upstream refresh

| Package | Locked | Latest stable observed in official release list | Exact tag commit |
|---|---|---|---|
| swift-crypto | 4.5.2 | [5.2.0](https://github.com/apple/swift-crypto/releases/tag/5.2.0), Nov 24 | b0b1963823fe828065ef49c09c8c9489f43cf7be |
| swift-nio-extras | 1.35.2 | [1.35.4](https://github.com/apple/swift-nio-extras/releases/tag/1.35.4), Dec 2 | 4534b6f4cbe78fb0948613f9c141c7f2542e5664 |
| swift-nio-ssl | 2.37.6 | [2.37.8](https://github.com/apple/swift-nio-ssl/releases/tag/2.37.8), Nov 26 | e6f8ff479955f619238063b7897269997e739fa6 |
| swift-certificates | 1.21.1 | [1.21.2](https://github.com/apple/swift-certificates/releases/tag/1.21.2), Nov 23 | ac5e08be49ab662815859ef1029b757fa857ae2c |

Official release records, tag refs and relevant source blobs
inspected. Repository-scoped advisory API endpoints were unavailable
through the connector; targeted published advisory pages and existing
Dec 7 ledger consulted. NOT a fresh exhaustive 27-package advisory scan.

Crypto 5.1.2 (3280a5f72874d2f73bf25551bbb64f524c76d834) fixes
[X25519](https://github.com/apple/swift-crypto/security/advisories/GHSA-rch3-xxjq-365j)
and [explicit Scrypt maxMemory](https://github.com/apple/swift-crypto/security/advisories/GHSA-c24m-vphm-p22w).
The [VOPRF](https://github.com/apple/swift-crypto/security/advisories/GHSA-jwv7-rv4f-rff2)
fix was recorded in 5.0.3. 5.2.0 additionally corrects default
Scrypt memory-limit behavior and wrong algorithm labels for
Curve25519 private keys per its release notes. Prefer 5.2.0 for
the first bounded experiment for these concrete changes, not merely
latest-version selection. The historical 5.1.2 Apple builds and ARM64
API probe are not evidence for 5.2.0. Both manifests are identical
(blob 47e0b95fd276fd53d54ef9312a0b9e24accce4f6; tools 6.2,
ASN1 from 1.2.0; locked ASN1 1.7.4). Actual platform/floor evidence open.
Extras 1.35.4 fixes Content-Length overflow; prior isolated macOS
experiment passed 161 Debug / 157 Release selected tests and upstream
overflow regression. Combined graph and Linux still unqualified.

Separate SEC04-X509 review: 1.21.2 Signature.swift (blob
4e88768c7c0d8f23b5913d603f0b0e03e8b2da27 vs
cdbce5d8d5cb7c16a271efb864faa687a7359f04 at 1.21.1) extends
octet-aligned signature BIT STRING validation beyond the earlier
Ed25519-specific check. Review reachability, including host injection,
applicable regressions and whether a consumer-enforced floor is
needed. No exploitability or advisory classification follows from
this source diff. Not included silently in the two-pin experiment.

## SEC04-A — proposed official partial graph

[Patch](SEC04-OFFICIAL-PARTIAL-GRAPH.patch) and
[machine-readable plan](SEC04-SHIPPING-GRAPH-PLAN.json) are prepared,
not applied. Four replacements in three active manifests:
Crypto from 5.2.0 (>=5.2.0,<6.0.0) in root, Conformance SwiftFixture,
Examples/StdioServer; Extras from 1.35.4 (>=1.35.4,<2.0.0) in root.
Do not hand-edit locks or alter frozen donor copies.
Keep SSL, Hummingbird and Collections requirements and all other
pins/source unchanged for this diagnostic. This is explicitly NOT
a secure shipping graph.

Incoming-constraint review: root and both live fixture/example
Crypto requirements exclude 5.x. Locked Swift Certificates 1.21.1
allows 3.12.3..<6.0.0 (manifest f43f1aa80e2af5f49ffc9f26e5cb62f4062055d4);
Extras 1.35.4 default stable path allows 3.0.0..<6.0.0
(a90bc6d27cef40f54edf88a9718b0aed29c6bf2c).
Hummingbird 2.29.0 (b93f17cdbeeaac73f9d11ac71fe7a8c2c9e989b4)
allows Extras from 1.34.1; AHC 1.35.0
(d08f7678f14b0a39921c5f84d9b54ba8e98004c9) from 1.26.0.
These are declaration-level checks, not actual SwiftPM resolution.

Root, Conformance SwiftFixture, HTTPServer and InProcessClient have
27 identical baseline pin states each. StdioServer and Tools/StdioFixture
have 13 each, with preexisting Async Algorithms 1.1.7 vs root 1.1.5
and Collections 1.7.5 vs root 1.6.0 drift. Preserve historical locks;
resolve each independently; never copy 27-pin lock into 13-pin cases.
Intended changes: two in each 27-pin lock, only Crypto in each 13-pin
lock. Unexpected resolver outcomes HOLD for review, not an authorized
upgrade. Actual target/platform graph and consumer-enforced minima
must be demonstrated, not inferred from retained lock count.

## SEC04-B — independent BoringSSL block

[Official advisory](https://boringssl.googlesource.com/boringssl/+/main/docs/advisories/2026-09-29.md)
requires fix 9b639f5b3b086508c03f6a4a1792e4a6043777ac or later.
NIOSSL 2.37.8 still declares vendor
8eb25be6fa18d475291122887a7bccd3762ff236; affected v3_purp.cc blob
5a735c707bae682167d9af343d45d308aae0c5d6 identical to locked 2.37.6.
Crypto 5.2.0 independently vendors
0226f30467f540a3f62ef48d453f93927da199b6; corresponding blob
fbe08767bea553ea406101cc0948a1df202a4ed2 identical to 4.5.2.
Both retain old setup_dp/setup_crldp paths. Swift Crypto advisory
fixes do not clear its independent native component issue. Prior
Linux/POSIX NIOSSL source-level reachable verification path remains;
Crypto and Apple backend reachability remain separate. The
[Nov 24 advisory](https://boringssl.googlesource.com/boringssl/+/main/docs/advisories/2026-11-24.md)
explains modern BoringSSL non-applicability for CVE-2026-121482;
do not transfer that conclusion to old vendor snapshots.

Prefer verified official upstream fixed releases. If unavailable,
waiting versus an explicitly maintained versioned backport
distribution is a separate decision. Root fork URL, local override,
private lock or mirror alone cannot solve all transitive package
identity/location/constraint requirements. Require both vendored
namespace/provenance checks, consumer resolution, mapped upstream
regressions with trust verification intact, NOTICE and migration
back to official release. Prior 181/181 macOS backport tests are
diagnostic only, not the mapped regression or distribution proof.
No upstream mutation, fork, verification weakening, supported-profile
reduction or dependency admission authorized.

## Next bounded execution

1. Maintainer approve exact SEC04-A experiment and preferred
   official-only SEC04-B direction. Use isolated clean worktree and
   approved exclusive host/capacity; no automatic deletion/CI dispatch.
2. Apply only the reviewed patch. Resolve six active packages with
   actual Swift 6.4.2 (not hand-edited locks); compare URL/version/revision,
   graph and actual clean checkouts. Root and fixture shared pins
   agree; examine preexisting stdio drift. Use existing graph/workspace
   and external-consumer auditors adapted to actual new lock identity.
   Stop before heavy tests on unexpected graph drift.
3. Targeted qualification: four previous Crypto cursor/Skills/projection
   tests, official Crypto and Extras regression witnesses, HTTP/TLS/
   OAuth/lifecycle, SQLite boundary/store and LoopbackProtected/
   ConsumerClosure. Named receipts, exits, guards, exact graph audits.
   Debug/Release and applicable native x86_64, ARM64 and Apple lanes.
   No transfer of historical isolated component evidence.
4. Only after BoringSSL/X509 disposition and review of the stabilized
   graph, run full final-candidate root/fixture builds, all applicable
   tests, frozen official conformance, versioned external consumers,
   complete refreshed advisory inventory (including native components),
   provenance/license/NOTICE/SBOM, independent security/API review.
   Existing RC1 gates unchanged. No general shipping/security claim.


## Maintainer policy and execution decision — 2026-12-08

The maintainer ratifies [Dependency security and open-source contribution
policy](../SECURITY-POLICY.md): upstream first, official versions,
evidence-led product-specific dispositions and continued independent
work. SEC04-A's exact isolated Crypto 5.2.0 / NIO Extras 1.35.4
experiment is authorized; SEC04-B stays official-upstream-first,
no fork/distribution exception or risk acceptance. SEC04-X509
remains review-required. Private upstream coordination is authorized;
the Swift security process and Swift Crypto's reporting instructions
require private handling of suspected downstream vulnerabilities.
Do not open public security issues or PRs for unconfirmed applicability.
Prepare two narrowly factual private submissions, with public advisory
reference and no exploit material or private receipts; record delivery
only after actual submission. The private vulnerability reporting
endpoint/account interaction is not available in the repository
connector. No reports submitted as of this checkpoint.


## SEC04-A authorized manifest candidate / execution handoff

The four approved manifest substitutions have now been applied in the
isolated task branch at execution/preflight commit `397e842f5bbce0c9a9ff2b00f974c900121032eb`,
tree `0fe4b13d072e0834db3f62d089a56dd29630a716`.
All three active manifest blobs match the earlier prepared plan exactly.
The six existing lockfiles are deliberately unchanged pending actual
SwiftPM resolution; this commit is **MANIFESTS_APPLIED / RESOLUTION_NOT_RUN**,
not a usable qualified package graph. No Swift production source or
dependency checkout has been edited. The plan retains its historical
PREPARED_NOT_APPLIED status.

New guarded resolver Tools/Qualification/Security/resolve_sec04.py,
blob b27b472c4ac013cd1acd9ed74328d90551548825, reuses the unchanged
Linux ownership and graph helpers from PR #30. Requires a clean
detached exact candidate, new separate output/scratch/cache, native
Ubuntu 24.04 x86_64 Swift 6.4.2, 10 GiB resolution-only entry headroom
and unchanged 4 GiB live guard. Eight synthetic pin-delta controls
authored; not executed here. The analysis runtime has Swift 6.2.1
and cannot retrieve the exact Python script over DNS; no native
qualification or actual self-test result claimed. The resolver
runs six independent package resolutions, stops on unexpected pin
or graph/source drift, verifies remote checkout identities and local
SDK path, retains before/after real locks and stage receipts. No build,
test, cleanup, upload or dependency admission. First unexpected graph
shape remains HOLD for review, not a bypass.

The [working vulnerability ledger](SEC04-VULNERABILITY-LEDGER.json)
implements the new policy for the selected known findings; it is
not an exhaustive advisory scan or artifact-level VEX publication.
Private report texts are prepared for manual submission through the
official upstream security channels. No public issues, report delivery,
fork, risk acceptance or security clearance. Public-facing SDK
vulnerability intake must be separately verified before release.


## Upstream coordination checkpoint — 2026-12-08

Maintainer reports that the private SwiftNIO SSL submission has been sent.
Record `PRIVATE_REPORT_SUBMITTED_OPERATOR_REPORTED`; private report identity,
contents, reply and independent delivery verification are not recorded here.
Swift Crypto remains a prepared applicability inquiry, not submitted. No
upstream confirmation or security/risk admission follows. The existing
SEC04-A isolated resolver is operator-reported in progress; result not yet
returned. The original exact execution candidate and all active manifests,
locks and source remain unchanged by this evidence successor. Continue
independent RC1 implementation and qualification review.
