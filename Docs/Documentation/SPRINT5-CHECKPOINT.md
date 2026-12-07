# Sprint 5 documentation checkpoint

Status: review required. The source baseline is `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`; the Sprint 4 documentation parent is `ce208bcaad83482f3c469d791e19c207fb42caf4`, tree `5aebf0e07ef37b6cc0ed9b093d7ae0a4fecccd29`. The branch is `docs/docc-developer-portal`. The exact checkpoint commit and tree are obtained with `git rev-parse HEAD HEAD^{tree}` after commit; a commit cannot contain its own final identity.

## Decisions and historical evidence

The maintainer ratified the scoped D00, D01 and pilot decisions and authorized A1/A2 content work; renderer security and public publication remain HOLD. See [SPRINT5-DISPOSITIONS.md](SPRINT5-DISPOSITIONS.md). These decisions do not freeze the SDK API or admit any platform, security or release. The original 2,559-entry matrix and individual overlays are preserved; the ratified starting distribution is 10 documented, 774 partial, 1,766 missing and 9 contradictory.

## MCPProtocol coverage and review

The real public graph has 764 entries: 124 SDK source-located entries, 620 mappings for 155 frozen schema definitions, 16 framework-origin entries and four location-absent synthesis candidates. These are graph entries, not necessarily distinct SDK-authored declarations. The starting module distribution was 8 documented, 23 partial and 733 missing. [SPRINT5-protocol-coverage.json](SPRINT5-protocol-coverage.json) proposes 188 documented, 568 partial and 8 missing. This is a review proposal, not owner acceptance; the broader proposed 2,559-entry distribution is 190/1,319/1,041/9. Source comments, rendered pages, review status and origin are separate fields.

Seven hand-authored source files have documentation-only edits, with grouped DocC extensions and dedicated RequestID case pages. Across all 12 MCPProtocol Swift files, removal of documentation-comment lines from both this checkpoint and the Sprint 4 parent yields identical source. The graph extraction comparison with the same compiler and options confirms the exact 764 public identities, kinds, accessibility, declaration fragments, signatures, availability and relationships match the baseline extraction. This does not establish behavioral equivalence to a later integration branch. RequestID case extensions resolve separately without changing the enum declaration, and retain the ratified initializer/direct-construction distinction.

The 20 framework/synthesis candidates have individual source-origin and actual rendering observations in [SPRINT5-framework-review.json](SPRINT5-framework-review.json). Their pages currently display inherited placeholders; SDK-specific implications and proposed exception rationale need owner review. No exception has been approved. The 147 historical framework entries outside the earlier proof remain presentation NOT_ASSESSED.

## Frozen-wire definitions

[The canonical draft model](SPRINT5-schema-model-draft-155.json) has SHA-256 `b2ac4b1189ed2098981f9063b80f7026512aa543a4922a60f9503caf113f86ec`. It binds descriptions to frozen schema SHA-256 `ef70b61f99b6d2e5e3b46863822eab08dff6a45bedc7a08914e0e5b133f40203` and individual definition hashes. The generator verifies exact schema and graph identities, public access, kind, paths, unique mappings and the 155/620 cardinality, and refuses an existing output directory. Repeated generation was byte-identical. The 16-definition proof was independently reviewed and converted before scaling. The first combined proof produced four duplicate-extension diagnostics and failed; [the failure](SPRINT5-evidence/duplicate-extension-failure.json) is retained. A fresh 64-extension proof succeeded without diagnostics.

The scaled candidate renders all 620 role pages with abstracts and 465 active cross-links from markers, definition properties and aliases to their canonical definition. All 139 non-representative canonical pages retain visible semantic-review notices. An independent agent checked 61 additional definitions against schema and context, then the remaining 78 complete frozen JSON Schema bodies, corresponding TypeScript declarations/signatures and selected normative/projection material. Its point-in-time check of the final model found no remaining concrete factual error in those 78 summaries or added caveats. This is not exhaustive protocol-prose or runtime review, proof of role-specific completeness, or owner acceptance; the 139 definitions are deliberately still partial. The metadata's 78 top-level review label is conservative and predates the deeper inspection. In particular, future detailed review must cover sampling-tool capability negotiation, subscription acknowledgements as accepted subsets, request-scoped progress, and what actually validates base64. Differences in JSON Schema and TypeScript numeric type expressions do not by themselves establish a defect or authorize broader validation. The model also distinguishes protocol deprecation from Swift API availability and release admission.

[Understanding the Swift MCP SDK Wire Model](../../Sources/MCPProtocol/MCPProtocol.docc/UnderstandingWireModel.md) introduces the frozen authority, exact JSON, request identities, shapes, projection, validation, limits and errors. Its example was type-checked. Browser inspection covered the article, RequestID cases and representative generated definitions on a local server; it did not constitute a new full portal qualification.

## Final native module verification

On the authorized Mac Studio, macOS 27.3 26C5056a, Xcode 27.2 27B52, Apple Swift 6.4.2 (swiftlang-6.4.2.1.9), the final isolated incremental module build, symbol extraction, `ProtocolValues.swift` type-check and DocC conversion each returned 0. Network access was denied; automatic resolution and prefetching were disabled; two build jobs were used. The output is `/private/tmp/swift-mcp-sprint5-module.FBqgv3dN/MCPProtocol-deprecation.doccarchive` on that host. Its 829-file manifest, formed by hashing each sorted relative file path and SHA-256 pair encoded as compact JSON, has SHA-256 `c7c5927a72ad2ae7c986dfd6aa9c93e72e15da0633e2a333430e8c75999937b0`. The extracted graph has SHA-256 `e90336a61b7cfe2a5c2d1e1f4721866800001dcfa54df6a47201582577ae7716`. The final DocC diagnostics list is empty; stderr for extraction, example and DocC is empty. Receipts are in `SPRINT5-evidence/`.

The exact replay follows; `P` is the isolated staged source and build directory, not either live checkout. An 8 GiB free-space guard preceded execution.

```sh
P=/private/tmp/swift-mcp-sprint5-module.FBqgv3dN
SDK=$(xcrun --sdk macosx --show-sdk-path)
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' swift build --package-path "$P/source" --scratch-path "$P/build" --cache-path "$P/cache" --config-path "$P/config" --security-path "$P/security" --disable-sandbox --disable-automatic-resolution --disable-prefetching --jobs 2 --target MCPProtocol
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' xcrun swift-symbolgraph-extract -module-name MCPProtocol -I "$P/build/out/Products/Debug" -target arm64-apple-macosx15.0 -sdk "$SDK" -output-dir "$P/graphs-deprecation" -minimum-access-level public -skip-inherited-docs -emit-extension-block-symbols
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' xcrun swiftc -typecheck -target arm64-apple-macosx15.0 -sdk "$SDK" -I "$P/build/out/Products/Debug" "$P/ProtocolValues.swift"
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' xcrun docc convert "$P/source/Sources/MCPProtocol/MCPProtocol.docc" --additional-symbol-graph-dir "$P/graphs-deprecation" --fallback-display-name MCPProtocol --fallback-bundle-identifier org.swiftmcp.pilot.MCPProtocol --no-transform-for-static-hosting --warnings-as-errors --diagnostics-file "$P/docc-deprecation.diagnostics.json" --output-path "$P/MCPProtocol-deprecation.doccarchive"
```

The coverage utility tests (14), generator tests (5), and site-assembly tests (4) passed. This module archive is not a replacement for the earlier four-module merged portal or a complete release portal.

## Renderer and publication

[The bounded renderer disposition](SPRINT5-renderer-security-disposition.md) records the final candidate's locked dependency provenance and actual webpack bundle observations, including the five affected packages observed in browser resources. The 95 package findings and 147 advisory records remain historical evidence. Vue-i18n 8.28.2 and relevant merge APIs are bundled; current evidence neither proves unreachability nor establishes exploitability. The exact upstream fix commit remains `c215689a67cec9742b7253befbd650b0d47973ea`; the functional source changes are separate review patches, not an official release or upstream submission. Security-owner analysis and an approved remediation or decision are still needed.

The publication assembler rejects symlinks, nested output, selected private filenames, source/evidence paths and local-path or credential markers before copying. Its tests pass and it assembled the earlier merged archive locally with project-root entry and fallback preserved. These checks are a preliminary screen, not an exhaustive public-content approval. A separate attempt to assemble the new module-only static archive exited 2 because that archive lacks the merged archive's canonical `/documentation` entry; its contents passed the preliminary archive scan. The failed attempt is not merged-site evidence. The Sprint 4 full browser matrix applies to its recorded inputs and was not rerun here.

## Drift and next work

A read-only remote check observed integration head `0dd3874c3c805c8d74fa330a10e8eea2adf0ffc1`, tree `7bab2a7c657fdde65877371f71105199523ba05f`. At that observation the source and root manifest/lock diff from the original baseline lists only `Sources/MCPHTTP/HTTPTransport.swift` and `Sources/MCPHTTP/HTTPEventLoopOwner.swift`; the branch may advance again. No rebase or merge was performed. Before transplant, compare the eventual approved source and dependency identities, regenerate affected module graphs, re-review changed contracts, transplant documentation-only commits and rebuild the full portal.

The SQLite overflow observation was sent separately to the qualification owner; see the linked disposition. For the next tranche, first obtain review of the remaining 139 canonical definitions and framework exceptions, then apply the same source-first, module-batched method to stable MCPServer and MCPClient contracts, with special scrutiny of task lifetime, cancellation, ownership, errors and transport boundaries. Continue to hold active HTTP files until their owner clears the contract. No PR, Pages activation or public deployment is authorized by this checkpoint.

For deterministic regeneration from this checkout and the retained extracted graph, choose a **new** output directory and run:

```sh
python3 Docs/Documentation/sprint5_generate_wire_docs.py \
  --model Docs/Documentation/SPRINT5-schema-model-draft-155.json \
  --schema Sources/MCPProtocol/Resources/schema.json \
  --mapping Docs/Documentation/generated-mapping-audit.json \
  --graph /private/tmp/sprint5-MCPProtocol-deprecation.symbols.json \
  --output /private/tmp/sprint5-deprecation-generation-verified --require-all
diff -rq /private/tmp/sprint5-deprecation-generation-verified Sources/MCPProtocol/MCPProtocol.docc/GeneratedWireReference
```

The schema is also byte-identical to `Reference/Protocol/schema/2026-07-28/schema.json`. The coverage report can be reproduced from the graph and extracted DocC `data/documentation` JSON using `python3 Docs/Documentation/sprint5_protocol_coverage.py --graph <graph> --render-root <render-data-directory> --docs Docs/Documentation`.
