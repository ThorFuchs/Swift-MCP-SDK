# RC1 task dependencies and milestone admissions

> Historical preparation snapshot: the diagram and sequencing below record the earlier preparation state, not the current critical path. The current [living execution queue](RC1-SPRINT-PLAN.md#5-living-execution-queue) implements the ratified sequence: [Wave 1 RC1 closure](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/23) is active; [Wave 2 Full Tasks](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/24) follows its Control Tower milestone; [Wave 3 Advanced Authorization](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/25) follows the Wave 2 milestone. Existing RC1 safety, deployment and admission gates still apply; full Tasks and A6 are not added as RC1 prerequisites.

**Status** Control Tower accepted the sequencing direction. Native lanes, protected actions and exact milestone admissions remain pending. The [sprint plan](RC1-SPRINT-PLAN.md) holds the prioritized queue and stable task IDs. The backward roadmap and U00–U08 still govern release gates. [Mandate #12](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12)

## Critical path and current control points

```mermaid
flowchart TD
    S00[S00 accepted] --> T01[S01-T01 interim admission]
    T01 --> T02[S01-T02 private byte custody]
    T02 --> T03[S01-T03 preservation admission]
    T03 --> U01[S01-T04 and T05 scaffold proof]
    U01 --> M01[M01 Preservation and scaffold]
    POLICY[S01-T06 runner policy] --> M01
    M01 --> S02[S02 native feasibility and distribution review]
    H3[Official H3 link and its exact graph] --> S02
    S02 --> M02[M02 Distribution and feasibility]
    M02 --> CORE[S03 Core closure]
    M02 --> HTTP[S04 HTTP closure]
    M02 --> COMPAT[Exact Core compatibility witness for HTTP]
    COMPAT --> HTTPFINAL[HTTP final compatible graph proof]
    HTTP --> HTTPFINAL
    CORE --> M03[M03 Donor closure]
    HTTPFINAL --> M03
    M03 --> SDK[S05 Core and S06 HTTP conservation and integration]
    SDK --> IPC[S07 production MCPInProcess]
    IPC --> M04[M04 Unified SDK]
    M04 --> FINAL[S02-T07 final versioned SDK consumer evidence]
    M04 --> PROFILES[S08 profiles and S09 freeze]
    FINAL --> M05[M05 Deployment and freeze]
    PROFILES --> M05
    M05 --> S10[S10 exact candidate qualification and Go/No-Go]
    S10 --> M06[M06 RC1 decision]
```

The first unclosed controlling chain is exact T01 review → explicit private roots → T02 → T03 → native U01 plus runner policy. No runtime is inferred from preparation. H3 is a second controlling uncertainty. If it blocks product-floor or graph proof, request scoped operator/owner authority for S04-T02 before a final M02 decision. M02 can record passed diagnostics and unresolved blockers with explicit scope. Final admission of an applicable graph still requires the real official backend link. Core compatibility for HTTP is a reviewed cross-repository witness. No donor tag, merge, or source cutover is implied.

### Feasibility and final graph proof

S02-T07 currently combines two different subjects. Split its execution in the living queue while preserving its task ID and complete exit criteria.

- **S02-T07 feasibility substep.** After the applicable floor/graph evidence and a proposed layout, inspect the exact diagnostic dependencies and external consumer isolation proof. Diagnostic consumers may use upstream versions and a local subject. Resolve exact conflicts and present provisional versus admitted scope to the Control Tower at M02. M02 owns the explicit layout/release dependency decision and any proposed exception.
- **S02-T07 final substep.** Complete the fresh versioned SDK consumer and exact shipping manifest/lock/checkout proof after a versionable combined tree exists under M04. A designated private or locally versioned, explicitly approved witness can be proposed if necessary. Final acceptance awaits an independently reviewed authentic versioned external consumer. Gate M05 and M06 on the final proof. Revalidate it whenever S09/M05 freeze changes relevant source, manifests, locks, checkout identities, product layout or versioned consumer binding. M06 uses evidence for its exact final candidate.

The split removes the cycle in which S05 would await a versioned combined SDK consumer before there is a combined SDK. The Control Tower accepted this sequencing direction. The final S02-T07 and applicable official H3 gates remain required. Distribution/layout and early H3.1 host/owner decisions retain their protected scope. [Accepted direction](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/16#pullrequestreview-6203633331) · [Early H3.1 decision packet](S02/H3-EARLY-DIAGNOSTIC-PACKET.md)

## Task-level predecessor and boundary matrix

The arrows below name required evidence or an admission point. Preparation may proceed from the exact published source where a row says so. All native/maintenance and protected actions still require the appropriate authorization.

| Tasks | Predecessor and completion boundary |
|---|---|
| S00-T01 → T02 → T03 → T04 → T05 | S00 accepted at PR #9. Preserve the baseline; no replay. |
| S01-T01 → T02 → T03 | Corrected exact T01 review plus explicit roots before T02. T02 byte ledger precedes T03 custody/exclusion and off-volume decision. |
| S01-T04 → T05 | U00-B.3 before planned native scaffold. T04 exact PR #2 Apple proof. T05 same scaffold on each separately admitted Ubuntu architecture/toolchain. |
| S01-T06 and M01 | Prepare runner policy independently. T06 precedes workflow dispatch or enrollment. M01 requires T03–T06 evidence/decisions with all applicable scope. |
| S02-T01 → T02/T03/T04/T05 | Static T01 starts before M01. Native lanes require applicable authorization and reviewed inputs. T02 current Mac/cross-link, T03 actual minima, T04 each Ubuntu architecture, T05 selective W0. Record applicable lane separately and preserve unavailable/no-go decisions for review. |
| S02-T06 → T07 feasibility substep | Build the distribution/layout decision from actual, product-specific floors and consumer isolation evidence. If H3 is needed earlier, obtain a narrower protected-action decision for S04-T02. Preserve unproved scopes at M02. |
| S03-T01 → T02; S03-T03 | Confirm exact teardown/ownership before combined aggregate bounds evidence. The physical HTTP-client lifecycle counterpart uses the appropriate reviewed Core/HTTP pair and remains independent of CT01's regression result. |
| S03-T04, T05, T06, T07 → T08 | Sampling and Skills native reruns can be prepared independently. Authority is a separate explicit decision before any frozen-reference change or API freeze. PR #65 exact head, CI, corrected external witness and D2–D6 plus latest-base qualification feed the Core closure review. T08 includes fresh Core versioned consumer, API, docs and supply chain. |
| S04-T01/T02/T03 → T04/T05 → T06 | Historical NIO revert and H4 cooperative seam remain separate diagnostics. Official no-patch graph, real H3 optimized fixture link and physical H4 writer ownership gate feed exact-set H5 and independent external consumer. T06 requires reviewed compatible immutable Core identity and release evidence. |
| S03/S04 → M03 → S05-T01 → T02/T03 → T04 → T05 → T06 | Obtain exact read-only donor closures before source mutation/cutover. Preserve byte-identical import and reviewed integration adaptations separately. Core SDK tests run on the exact imported tree. |
| S06-T01 → T02 → T03 → T04 | Requires accepted HTTP closure and compatible S05 baseline. Preserve HTTP product boundaries; dependency edge admission remains an explicit decision. Qualify through exact integrated entry points. |
| S07-T01 → T02 → T03 → T04 → M04 | Stable integrated boundaries first; approval of public/ownership contract precedes implementation. Preserve test-first RED, bounded ownership and separate physical loopback/external comparison. |
| S08-T01/T02/T03/T04/T05 → S09-T01/T02/T03/T04/T05 → M05 | M04 integrated exact tree first. A/B/C/D and actual minimum-OS receipts remain required. Reconcile final donors, API, security/license/SBOM, and ownership. Developer Kit remains independent, with distinct acceptance/publication. Final S02-T07 evidence is required before M05 closes. |
| S10-T01 → T02 → T03 → T04 → M06 | M01–M05 admitted. Freeze exact source/graph, execute named qualification matrix, obtain independent Go/No-Go and record explicit maintainer decision. Tag/publication approval remains separate. |

Scheduling constraint: treat Studio heavy Core/HTTP/SDK legs as one serialized resource unless the operator verifies otherwise. Treat MacBook runner services as one physical resource until verified. A queue slot requires host, toolchain, processes, work volume and measured free space. Parallel static review is independent of host booking. Avoid any duration forecast until the pending operator/owner decisions and exact missing witnesses are resolved.

## Integrated M01 baseline

PR #11 was squash-integrated as `cfbf1c892ecf9b88e75973a14cf01949a64c8408`, tree `073a71e94e2d4e4c20c02116310aafe10716ee84`, matching the independently reviewed T01 candidate tree. PR #15 followed as `d426c140d10a8c5997bd0893f94bf44a25a46afc`, tree `f01ce7a9ee373e6e9544e775f69f532731cb0530`. Integrated inventory blob `974a73b62a525977157e96f5235367a8e4f53d0d` preserves SHA-256 `7e678b6a2556dd06feac7b6be1293961564c22383eb4319e0baf1557ec87b428`. Integrated Agents-App blob is `109320c6e76721035e41dcd5138d9f62774b9770`.

Focused successors #17, #19 and #18 target that combined main. Before updating root-status documentation, each predecessor's changed paths and blob identities matched its original branch, and the admitted inventory and contract were preserved. Original PR #13, #14 and #16 branches remain available for review. The first-wave preservation root and mappings were confirmed, but its path was unavailable on the host. No private bytes have been checked.

## Reconcile the M01 stack after authorized integration

1. Preserve and compare exact independently reviewed PR #11 and #15 heads against actual live refs. The single [batched maintainer request](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12#issuecomment-7439705646) requests their exact scopes. After the authorized integration, record the actual new main commit/tree, both GitHub merge identities, the byte-identical T01 Git blob and SHA-256, and the Agents-App blob. A changed scope requires revalidation.
2. Preserve the original PR #13, #14 and #16 branch heads as review history. Compare each complete current stacked patch against the historical #11 base `4b5ca6e24b51b7f24ae127f541594ffc10ae5a26`. Create a fresh successor review branch per packet from actual integrated main. Apply only that stack slice. Compare (a) the path set against the old focused delta, (b) every changed target blob against its exact reviewed/current predecessor, and (c) the inventory and all unrelated main paths against actual main. Do not fast-forward or retarget as though a squash preserved ancestry.
3. Re-run each packet's appropriate static/synthetic controls against the new base. Add successor PR links to the prior review thread when authorized. Preserve the independently reviewed and later prepared source identities in each return. Unrelated change, conflict, dependency drift or different evidence bytes require review. Keep PRs #2–#8 and both donor histories intact.
4. Reconcile the U01 scaffold separately after the respective exit decisions. PR #2 stays the native scaffold test subject at its exact historical commit/tree. A successor including roadmap or custody docs receives a fresh docket and scope-aware revalidation.

## Source and milestone return

Live discovery for this update found SDK main `2664f20afa89a0623ff6e7f8166821321d8b0471`, Core main `1b44c3c91d9f1ce128401e3ba2679555c11ab700` and HTTP main `2cbedd510b15f510c24373ea45ca4fc9cf754cbe`. The branch lists had 10, 18 and 24 advertised heads, respectively, before this preparation wave. Core PR #65, HTTP #21 and #29 and the SDK #2–#8 stack remain open. Live HTTP #21 is open at its historical H3 head and currently marked ready for review. Use existing exact evidence and refresh again before starting donor implementation. [Core PR #65](https://github.com/ThorFuchs/Swift-MCP-Server/pull/65) · [HTTP PR #21](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/21) · [HTTP PR #29](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/pull/29)

### First read-only donor preflight

| Gate | Exact read-only candidate and findings |
|---|---|
| S03-T01 Core teardown | Base Core main. `f40d373efcab14a10b139d84afe080cba208d582` / `59326aacd57dd3cc47492c4940184db9e0902c50` is nine commits ahead and zero behind. Combined `aaeb70b8534501dd08a7e5ebac716cb9e6965a74` / `afc395d4974735cdf49faf738570be8599556094` is ten ahead and adds the abrupt-teardown test and its fixture delta relative to the preceding teardown line. Both diffs include STDIO production/fixture/tests. Preserve individual and combined exact-tree proof separately. |
| S03-T06 Core PR #65 | The pinned candidate is six commits ahead and one behind Core main. Its merge-base diff touches Client.swift, the catalog/retained-state tests and contracts. Keep the candidate's existing native GREEN, unadmitted current-base combination, failed normal CI and independent HTTP identity proof as separate gates. |
| S04-T02 HTTP H3 | PR #21 is three commits ahead and one behind current HTTP main. H3.1 `ce47a4fabcb381f9d81d73b6855e4ac8393b2131` / `226acb782e7954bcdb3d8baf491667a0a9621b45` is two ahead and zero behind with only a diagnostic document and runner. It isolates official 0.5.0 on the H1 graph. The old default-backend failures and deprecated backend result are historical. The new native result is pending. [H3.1 exact contract](https://github.com/ThorFuchs/Swift-MCP-Server-HTTP/blob/ce47a4fabcb381f9d81d73b6855e4ac8393b2131/Docs/Release/H3_HTTP_SERVER_REASSESSMENT.md) |

Each milestone return identifies the exact base/candidate/tree, criteria and dispositions, evidence locators and archive hashes, unresolved decisions and next authorized wave. A changed candidate requires scoped revalidation. Independent Control Tower and operator decisions remain explicit. [M01–M06 milestone contract](https://github.com/ThorFuchs/Swift-MCP-SDK/issues/12)
