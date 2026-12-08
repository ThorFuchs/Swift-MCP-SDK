# Dependency security and open-source contribution policy

Status: maintainer-ratified 2026-12-08; applies to SDK development,
qualification and distribution. This policy supplements Agents-App.md,
the RC1 roadmap and accepted ADRs. It grants no release, merge, spending,
external-publication or dependency-change authority by itself.

**Upstream first. Evidence first. Minimal maintenance footprint.**

## 1. Scope and ownership

The SDK maintainer owns product risk and release decisions; upstream
maintainers own their libraries' fixes and supported distribution.
For each advisory, appoint an owner and preserve the original
advisory/version, exact package URL/revision, vendored native components,
affected products/backends/platforms, evidence and next review.
Do not treat a library name, aggregate scanner result, passing test
suite or version number alone as proof of product impact or clearance.

## 2. Intake and coordinated disclosure

Check upstream advisories, release notes, source and supported
reporting instructions. Distinguish published CVEs from newly observed
downstream exposure. Use the affected project's private security
reporting channel for suspected vulnerabilities or unconfirmed
downstream applicability, including known upstream CVEs. Search
for existing reports; avoid duplicate reports and public escalation.
Share a minimal factual report, affected version/source identity,
relevant environment, limits of evidence and request for upstream
guidance. Do not invent exploitability or claim a runtime reproduction
when only source review exists. No secrets, production data, private
logs, exploit material or undisclosed findings in public issues/PRs,
commits or Pages. Offer reviewed diagnostic/test evidence privately.
Respect upstream disclosure and attribution decisions.
If no response or appropriate contact is available, seek confidential
guidance via the applicable ecosystem security process.

For incoming SDK reports, use a verified private maintainer channel
(e.g. GitHub private vulnerability reporting if enabled). Until this
repository's intake and access settings are verified, do not claim a
public-facing contact or reporting capability; maintainers must
establish and publish the verified intake process separately before
release. Never request vulnerability details in public issues.
Acknowledge, triage, coordinate and communicate remediation timelines
according to severity and exposure; no unsupported SLA.

References: [Swift security](https://www.swift.org/security/),
[SSWG reporting](https://www.swift.org/sswg/security/contributor-found-vulnerability.html),
[SSWG maintainer guidance](https://www.swift.org/sswg/security/package-maintainer-received-vulnerability-report.html).

## 3. Remediation and shipping requirements

Prefer an official corrected upstream version, verifying the actual
fix and vendored source rather than just a release number. Contribute
minimal regression evidence, tests or a reviewed fix upstream when
useful; let upstream owners choose the correct integration strategy.
Preserve existing architecture and trust boundaries; never disable
certificate verification, weaken assertions, or suppress findings.

Use supported, version-based official SwiftPM dependencies and
consumer-enforceable safe constraints. Resolve each relevant package
independently, verify actual checkout identity, clean source, graph
and provenance. Refresh the full SBOM, native component inventory and
license/NOTICE review. Check downstream resolution from a fresh
consumer: root Package.resolved alone cannot impose a safe version.
Separate an isolated diagnostic patch or mirror from an approved
distribution. A temporary versioned backport is an exception requiring
explicit maintainer approval, named owner, bounded lifetime,
provenance, license obligations, one coherent transitive package
identity, regression and consumer/platform evidence, and a migration
plan to an official fix. Never silently adopt a permanent fork.

## 4. Product-specific vulnerability disposition

Maintain VEX-compatible statuses per exact product/artifact,
configuration, graph and backend:
- affected: exposure established; document impact and action.
- not_affected: affirmative justification and supporting evidence;
  absence of a reproduced exploit is not sufficient.
- under_investigation: unresolved applicability or missing evidence.
- fixed: actual corrected component and applicable proof for this
  identity; no automatic transfer to other versions/platforms.
These are evidence dispositions, not release approvals. A source
reachability finding is not necessarily a runtime reproduction.
A lockfile entry is not necessarily a linked/reachable component.
A low severity rating does not imply non-applicability.

A separately signed/recorded maintainer decision may accept a bounded
residual risk: precise affected releases/products/platforms, impact,
mitigations and their limits, owner, explicit review/expiry date,
upstream status, user-facing communication and reopening criteria.
Default HOLD while required security disposition is missing. Never
label an accepted risk fixed/not_affected or silently waive mandatory
safety, scope or release contracts. Independent review precedes final
shipping admission.

## 5. Continue independent work

Keep a single living release queue. Block only work that actually
requires the unresolved decision. Continue reversible implementation,
documentation, safe independent diagnostics, test-runner and
consumer preparation, and partial official-graph experiments. Label
results with exact source and graph; preserve all RED/HOLD records.
No final security/platform/conformance or distribution admission on
an unresolved shipping graph. Run the full final matrix on the
stabilized candidate; rerun affected scopes after changes.
Heavy runs, protected changes, merges, and releases still need their
own explicit authority.

Review this policy before changing dependency constraints or making
security/release claims. A separate public SECURITY.md/intake
configuration is a release deliverable, not implied by this record.
