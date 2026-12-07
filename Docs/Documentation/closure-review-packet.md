# Sprint 2 closure review packet

Status: review requested; neither D00 nor D01 is admitted. The immutable documentation checkpoint is commit `6ac7e9fa7d3836c7b5b39ebe6ec95d6d95f44e16`, tree `5a73bddad78d893cc4fe7752408f4a920689f3fc`. Its source baseline remains commit `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. Follow-on evidence is separate and does not replace the historical audit.

## Exact accounting and independent review

Run `python3 Docs/Documentation/closure-exact-reconciliation.py --help` for the pinned graph inputs. It cross-checks graph, matrix and semantic-ledger keys and source metadata and distinguishes their origins. The committed historical evidence is the original baseline. The independent reviewer is a separate read-only agent with the same conversation context, not a blind review, a human review, owner acceptance, or a full second audit of all symbols. The selection, expansion and detailed evidence are in `closure-independent-review.md`, `closure-sample.json` and `closure-http-expansion.json`; rerunnable selection is `closure-sample-replay.py`.

The original independent report incorrectly transcribes one checksum; the actual SHA-256 of `closure-http-expansion.json` is `504d431a888e134870544c9443037a2e14b0ffb92ff8501e7f94cbc966c7f13a`. The original report is retained unchanged. `closure-proposed-classifications.json` is a review overlay only, with four proposed changes and 2,559 exact graph keys; it does not overwrite coverage.json. Proposed totals are 3 documented, 777 partial, 1,769 missing and 10 contradictory. The original totals of 5 / 777 / 1,769 / 8 remain intact. The status of `busy` depends on the reviewer's incomplete-versus-contradictory taxonomy, and is not changed in this overlay. Owner disposition and independent acceptance remain open. The possible SQLite integer-overflow observation is a static owner-triage candidate, not an executed defect witness.

## Proposed task-contract wording for owner review

These are proposals aligned with the supplied owner direction, not owner-approved final text. They do not alter declarations or implementations.

- **Store semantics:** A successful write is visible according to the particular store's documented commit and consistency semantics. Persistence and restart durability depend on the backend, its configuration, and storage guarantees. The default in-memory store does not survive process restart. Persisting task state does not guarantee exactly-once execution or exactly-once external side effects.
- **Owner scope:** Loads and updates identify an owner; count operations may be owner-specific or global. Expiry and unfinished-task enumeration are runtime maintenance operations with their own scopes. These storage operations do not by themselves establish principal-level authorization.
- **`TaskRuntime.isRunning`:** Indicates that the runtime's job continuation remains installed (`jobs != nil`). Shutdown can finish the job stream before runtime cleanup clears that continuation; a true value therefore does not promise that new work will be accepted.
- **Unknown write outcome:** A create whose outcome is unknown is read back by the runtime. No equivalent read-back guarantee is established here for update, expiry, or maintenance writes.

Source and review references: `Sources/MCPTasks/TaskStore.swift`, `Sources/MCPTasks/TaskRuntime.swift`, and `closure-independent-review.md`. Escalate actual deviations from an accepted required contract to the relevant owner; this documentation packet is not a qualification decision.

## Synthesized and inherited symbols

Retain all 284 framework-origin graph records in the historical denominator; exact contextual USRs are not 284 independently authored SDK declarations. Separately record source ownership, SDK-specific conformances or behavior, inherited origin, graph representation and displayed presentation. An inherited placeholder alone is not adequate evidence. Review SDK-specific effects and constraints; standard-library semantics with no SDK-specific contract may receive a documented, owner-approved coverage exception linked to the inherited source. A destination outside the four-module proof has presentation unassessed, not pass or fail by assumption. Do not write redundant standard-library prose merely to increase coverage. Twenty-four other location-absent entries are synthesis candidates, not automatically framework members. Preserve platform and duplicate-representation caveats from the exact-set report.

## Source drift and subsequent reconciliation

The archived graphs and every conclusion in this packet bind to the original source baseline, not a moving branch. Compare the eventual approved integration commit and tree to that baseline, record file-by-file and package/toolchain/dependency changes, regenerate graphs for changed modules and affected dependents under an approved window, then compare graph identifiers, declarations, availability, relationships and comments. Reuse an old graph or review only when its input and extraction identities are demonstrated equal; review new, deleted and changed symbols and re-run cross-link and browser checks. Active HTTP production files remain under the qualification owner; source review or a later approved documentation patch is separate from changing them. Do not silently rebase, merge, or transfer admission.

## Proposed D02 entry and first tranche

D02 starts only after independent D00/D01 review and Control Tower admission. For each SDK-owned public API, use a meaningful summary and describe applicable semantics, parameters, return, errors/preconditions, ownership, isolation, cancellation, security, limits, availability and examples, with depth proportional to risk. First tranche: stable MCPProtocol core value and wire-model APIs, beginning with a small coherent set such as ScalarText, RequestID and related JSON values; resolve the RequestID contradiction with its owner before promising an invariant. Verify symbol coverage, semantic review, DocC diagnostics and compile-checked examples for that tranche before expanding. No API-freeze or release admission is implied.
