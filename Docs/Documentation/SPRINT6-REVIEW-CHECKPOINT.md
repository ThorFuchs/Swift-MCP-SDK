# Canonical-definition and framework-origin review

Status: `REVIEW_REQUIRED`, with a scoped SDK runtime observation requiring the Tasks/qualification owner's security assessment. This work is attached to source commit `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`, and documentation parent `c11f159e35b22889ed8669fc87068cef854690ae`. Renderer security and public publication remain HOLD. No owner exception, API freeze or release admission follows from this report.

## Finding: task-owner identity

**Observed on actual existing SDK build objects, not an end-to-end remote attack.** `VerifiedPrincipal` stores `ScalarText` issuer, subject and resource, whose equality compares UTF-8 bytes. `TaskOwner` converts those fields to Swift `String` and has synthesized `Hashable`/`Equatable`; `InMemoryTaskStore` compares owners in load, update and owner-specific count. `TaskRuntime` constructs `TaskOwner` from the principal for task operations. The two forms of identity need not have the same equality semantics.

An isolated probe using two hand-constructed principals with the same issuer/resource and subjects U+00E9 versus U+0065 U+0301, and the same known task ID, returned:

```text
utf8_equal=false
principals_equal=false
task_owners_equal=true
different_scalar_owner_loads_record=true
```

This confirms the in-memory store returned a record for the second scalar-distinct `TaskOwner` in this controlled call. It does **not** establish that a real issuer permits both identities, that an attacker can obtain the ID or reach a particular endpoint, or that the SQLite store behaves the same way. SQLite uses SQL comparisons in `SQLiteTaskStore.swift`; its collation and full behavior were not tested. No production fix or new authorization contract is proposed here. The owner should determine whether principal identity is required to remain scalar-exact, assess real ingress and both stores, and run independent negative and regression tests before making a security or release decision. The `TaskOwner` and containing `TaskRecord` inherited-inequality exceptions are on HOLD for that review.

The first probe link exited 1 because two required object files were omitted; its raw linker stderr is retained. The retry included the existing `MCPJSONSchemaAdapter.o` and `JSONRegexRuntime.o`, linked and ran with exit 0. No SDK rebuild was performed. The source, stdout, exits, both link receipts and input/object hashes are in `SPRINT6-evidence/`. `TaskStore.swift` and `VerifiedPrincipal.swift` in the staged build source match the baseline bytes. `ScalarText.swift` has the already-reviewed Sprint 4 documentation-comment changes; its non-documentation source was previously compared against the baseline. The reused build objects have recorded hashes, but this probe is not a clean rebuild or external-client qualification.

The host was the authorized Mac Studio, macOS 27.3 26C5056a, Xcode 27.2 27B52, Apple Swift 6.4.2, arm64. Network access was denied during compilation and execution. For the successful retry, with the retained source in `$P/taskowner-probe.swift`:

```sh
P=/private/tmp/swift-mcp-framework-presentation-20261207
B=/private/tmp/swift-mcp-sprint5-module.FBqgv3dN/build/out/Products/Debug
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  xcrun swiftc -parse-as-library -module-cache-path "$P/probe-module-cache" -I "$B" \
  -Xlinker -dead_strip "$P/taskowner-probe.swift" "$B/MCPTasks.o" "$B/MCPServer.o" \
  "$B/MCPProtocol.o" "$B/MCPJSONSchemaAdapter.o" "$B/JSON.o" "$B/JSONSchema.o" \
  "$B/JSONRegexRuntime.o" -o "$P/taskowner-probe-2"
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' "$P/taskowner-probe-2"
```

## Canonical definitions

[The 139-entry review ledger](SPRINT6-canonical-review.json) reconciles exactly the definitions outside the Sprint 5 representative 16 with **556 distinct mapped public graph entries**. Each record identifies the exact schema definition hash and pointer, pinned TypeScript declaration line, required and declared fields, SDK overlay dependencies, the reviewed summary, prior review depth and current observation. The previous independent reviewer inspected the 61 and 78 groups at the depths recorded in Sprint 5; this follow-up compared all 139 summaries with their frozen schema shapes and used selected dated normative text and overlay source to examine high-risk claims. It is a description-level review, not an exhaustive audit of every protocol paragraph or implementation path, and it is not independent owner acceptance.

The 139 remain classified **partial pending owner review** in the existing coverage matrix. Their generated pages still carry the review notices; a completed review is not the same as an accepted complete API description. In particular, 108 summaries use the boilerplate prefix “The frozen schema describes this definition”; that count is a writing-quality flag, not proof that all 108 are semantically wrong. The reviewed model itself was not silently edited or reclassified.

Specific proposed additions for the documentation owner:

- **Sampling request parameters:** when `tools` or `toolChoice` is supplied without declared `sampling.tools`, the frozen protocol requires an error; clients may modify or omit `systemPrompt` and ignore model preferences. Structural validation cannot check the negotiated capability.
- **Progress:** notifications refer to an active request token, stop after completion, and protocol progress must increase. A single projected value cannot establish those cross-message rules.
- **Subscriptions:** the acknowledged filter is the server-accepted subset. Acknowledgement ordering is per subscription on stdio; other subscriptions may interleave. A schema alone cannot correlate the two filters or enforce ordering.
- **Image content:** the schema calls the data base64 and uses a `byte` format annotation. That annotation alone is not evidence that the actual validator checks base64.
- **MRTR request state:** clients echo the opaque value only for the corresponding retry; the server treats it as attacker-controlled. The frozen protocol requires integrity protection when it affects authorization, access or business logic, subject to its stated exception. Schema validation is not replay prevention or identity verification.
- **Request and result metadata:** implementation-information fields are self-reported; they do not establish authenticated identity.

The pinned JSON Schema-versus-TypeScript numeric and `JSONValue` discrepancies, and the `PrimitiveSchemaDefinition` description-versus-union inconsistency, remain owner decisions. Do not repair the frozen authorities by inference. The retained ledger names the affected definitions and existing caveats.

## Framework-origin exception review

The historical inventory contains 284 synthesized framework graph entries in 19 modules. The existing four-module proof had assessed 137. Fifteen additional **presentation-only** DocC conversions from the retained symbol graphs and baseline catalogs assessed the remaining 147; all 284 now have an actual rendered inherited-placeholder observation. The four additional location-absent MCPProtocol synthesized initializer candidates are recorded separately and are not added to the historical 284 denominator.

[The framework review ledger](SPRINT6-framework-review.json) maps every entry to its precise graph identity, source origin, SDK owner declaration, source path, rendered-page hash and review recommendation. Recommendations are conditional, not approved exceptions:

| Recommendation | Entries |
|---|---:|
| Owner-specific equality or raw-value documentation review | 145 |
| Actor isolation, lifetime and executor contract review | 90 |
| Foundation error presentation and SDK error-contract review | 37 |
| Custom `LoggingLevel` ordering and range review | 8 |
| Task-owner identity hold | 2 |
| `TaskStatus` raw-value Codable review | 2 |

The pinned Swift interface shows `Equatable.!=` negating equality, RawRepresentable's default hash contribution using `rawValue`, actor assertion/precondition checks with different build-configuration behavior, and `assumeIsolated` requiring the expected executor. The MCPClient `LoggingLevel` ordering is SDK-defined, as are `ScalarText` byte equality and the task-owner issue. An inherited placeholder does not communicate those type-specific semantics. An exception for a standard operation remains conditional on adequate owner-level documentation and independent acceptance; no exception is granted here.

The new conversions were local non-static module archives for **presentation assessment only**, not a merged-site build, a warning-free quality gate, or release qualification. Thirteen modules had no DocC diagnostics; `MCPClientAuthorization` had missing parameter descriptions for `configuration` and `userAgent`, and `MCPHTTPClient` for `maximumMessageBytes` and `endpoint`. All 15 conversions exited 0 without `--warnings-as-errors`. The first shell wrapper passed MCPApps and then exited 1 on an empty array under `set -u` before the next conversion; the separate-output retry passed the remaining 14. [The diagnostics](SPRINT6-framework-diagnostics.json) and prior Sprint 5/Sprint 2 evidence are preserved.

Reproduce the review inventory with `python3 Docs/Documentation/sprint6_review_packet.py` from this worktree, while the named retained `/private/tmp` graph and render inputs exist. The script checks exact identities and source hashes; it does not itself perform or grant semantic review. The presentation inputs on the Studio are under `/private/tmp/swift-mcp-framework-presentation-20261207`; each module was converted with `xcrun docc convert [<baseline-catalog>] --additional-symbol-graph-dir <one-module-graph-dir> --fallback-display-name <module> --fallback-bundle-identifier org.swiftmcp.frameworkreview.<module> --no-transform-for-static-hosting --diagnostics-file <diagnostics> --output-path <module>.doccarchive`, under outbound-network denial. A disk guard requiring at least 8 GiB preceded each conversion. Missing catalogs were omitted as supported by `docc convert --help`.

## Custody and next action

At the last read-only check, the integration head and open draft PR #22 were `e0a5c6a99c1eb1273fe0c0d5e076efa98286956a`; Issue #26 remained open. A read-only comparison at that head showed no changes to `Sources/MCPProtocol/ScalarText.swift`, `Sources/MCPServer/VerifiedPrincipal.swift` or `Sources/MCPTasks/TaskStore.swift` since the pinned baseline; the only `Sources/`, root manifest or root lock differences were the two MCPHTTP files. This is source drift evidence, not a fresh runtime result on that head. The integration branch continues independently. Reconcile source and graph identities against the eventual approved integration candidate; do not transfer these results or rebase silently. The qualification worktree and PR were not modified.

The task-owner identity observation requires owner review before granting the related exceptions or advancing security-sensitive Tasks documentation. Obtain independent review of the 139 description assessments and conditional exceptions, settle the identified authority gaps, and address the concrete wording deficiencies. MCPServer and MCPClient authoring was not started. Renderer security and publication remain HOLD; no PR, Pages activation or public deployment was performed.
