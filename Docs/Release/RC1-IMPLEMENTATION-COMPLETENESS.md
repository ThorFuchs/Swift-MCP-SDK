# RC1 implementation completeness register — 2026-12-08

**Disposition: IMPLEMENTATION_CLOSURE_PARTIAL / FINAL_QUALIFICATION_NOT_READY.**

The current SDK declares all 20 library products and contains Swift source in every product target. This is a product/source inventory, not proof of contract completion. The release plan's 60 task rows, all 127 returned issue/PR records (30 open), 12 consumer-API gates and 10 journeys are mapped in the companion machine-readable register. Historical issue metadata is inventoried, not every closed issue body re-reviewed.

## New source conservation

The existing donor candidates were transferred without recreating their implementation. All transferred blob identities match the donor. They remain separate candidate branches, with original qualification scope and RED/HOLD history retained:

| Candidate | SDK commit | Required next |
|---|---|---|
| D1.2 client catalog identity | 52855e1 | Reconcile Client.swift with MRTR; native regression |
| STDIO child lifecycle | cdcba6e | Reconcile fixture with Core #67; real lifecycle proof |
| MRTR/Sampling | 2270b42 | Reconcile authority and extension result contract |
| Tasks/Skills consumer contracts | 93fd141 | Requalify exact composed candidate, historical HOLD retained |
| TaskOwner value contract | bbe90d8 | Value and private store-isolation qualification |
| H4 body/STDIO physical observation | 8769bee | Native witness; response head/static remains open |
| OAuth narrow RC1 scope | 7c111b4 | Qualify A1–A5 correction; deferred optional additions |
| Core #66/#67, #68, conformance portability, SEC04 | See register | Preserve candidate separation and exact identities |

## Remaining implementation / contract closure

- **IC01 — INTEGRATION:** Compose candidate deltas with explicit preimage checks, retain both sets of assertions, resolve Client.swift, fixture and NativeListenerTests overlaps. No blind merge or donor-wide transplant.
- **IC02 — SOURCE_AND_CONTRACT:** Close aggregate I/O, retained catalog/schema count/byte limits (D2/D3), resource/extension identity (D4), effective authorization-context lifetime (D5). Decide budget policy, atomic admission/no silent schema eviction, in-flight refresh/generation behavior. D6 native combined proof.
- **IC03 — RED_THEN_SOURCE_IF_NEEDED:** Prove actual suspended HTTP head/static response writes, then fix owned cancellation/join only if confirmed; preserve single terminal emission and recoverability. Body/STDIO probes do not establish this.
- **IC04 — DEPENDENCY_AND_ACTIVATION:** Qualify and admit Swift-JSON opt-in plain integer writer; official version and SDK WireCodec activation for Core #68, no change to default JSON spelling.
- **IC05 — API_CONTRACT:** Decide frozen TS/schema JSONValue authority; resolve RequestID public construction/validation contract, error mapping and documented semantics, including actual platform conditionals. No silent breaking change.
- **IC06 — FEASIBILITY_AND_SCOPE:** CA01-12 explicit dispositions, MF1/MF2 and AI1/AI2 pre-freeze feasibility, consumer import/typed examples, optional convenience and separate kit boundaries. No new required adapter/product by inference.
- **IC07 — SECURITY_AND_GRAPH:** Review SEC04 actual result, upstream native dependency status, security disposition, official resolved graph, licenses/NOTICE/SBOM and versioned consumer. Preserve HOLD.

Do not treat future Tasks Full, A6, optional Apple/Foundation Models adapters, additive convenience APIs or Developer Kit distribution as extra mandatory engine products. Retain agreed pre-freeze feasibility/review obligations and mandatory safety contracts within shipped products. Scope decisions must be explicit.

## Public API freeze

Historical documentation baseline: bc6c466071b39dcaac882942649c2581d29aacba; 2559 public non-SPI symbol graph entries in 20 products, 2559 review records, 2275 source-reviewed entries, 284 graph-origin entries. Those review records are not all documented/accepted API. Original classifications retained. Final symbol identities and platform variants are NOT_EXTRACTED on a composed tree. Per-module source blob inventory and historical count are in the register. Use the existing documentation graph/coverage tooling; resolve precise API differences, semantic defects and conditional exports before explicit freeze.

| Product | Historical public graph entries | Swift source files at audit base |
|---|---:|---:|
| MCPProtocol | 764 | 12 |
| MCPServer | 559 | 43 |
| MCPStdio | 103 | 5 |
| MCPServiceLifecycle | 80 | 4 |
| MCPObservability | 48 | 4 |
| MCPServerTesting | 44 | 5 |
| MCPClient | 268 | 9 |
| MCPClientStdio | 26 | 1 |
| MCPTasks | 126 | 4 |
| MCPTasksTesting | 26 | 1 |
| MCPTasksSQLite | 13 | 1 |
| MCPSkills | 27 | 3 |
| MCPSkillsClient | 34 | 1 |
| MCPTasksClient | 45 | 1 |
| MCPApps | 51 | 1 |
| MCPHTTP | 130 | 12 |
| MCPHTTPAuthorization | 62 | 6 |
| MCPHTTPClient | 23 | 2 |
| MCPClientAuthorization | 108 | 6 |
| MCPInProcess | 22 | 1 |

CA01–CA12 and CS3 A/B contracts remain visible. Review actual public consumer journeys; do not add redundant APIs for completeness alone.

## Qualification boundary

Native loopback qualification accepted scoped; older 69 required referee scenarios on the previously qualified exact tree and native donor receipts remain historical evidence. Neither is transferred to new source. SEC04 operator resolution and signed actual consumer evidence have not been returned in this review. All new code/transfer candidates here are PREPARED_NOT_RUN. No final SDK build or symbol extraction performed. Retain separate RED/GREEN witnesses before final qualification; then admit one immutable commit/tree, official resolved graph, toolchains and platform matrix. No merged PR, tag, release or change to frozen authority in this audit.

The JSON register records every sprint task, issue metadata row, open record disposition, all 20 product source inventories, CA gates and ten journeys. It is an auditable closure checklist, not a release certificate.
