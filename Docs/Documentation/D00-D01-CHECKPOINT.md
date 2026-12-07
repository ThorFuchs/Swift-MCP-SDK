# Sprint 2 D00/D01 evidence checkpoint

> Continuation: Review counts and direct-entry root-cause findings below describe the original checkpoint. See [SEMANTIC-REVIEW-CONTINUATION.md](SEMANTIC-REVIEW-CONTINUATION.md) for the current review ledger and [NAVIGATION-INVESTIGATION.md](NAVIGATION-INVESTIGATION.md) for the subsequent renderer investigation. Sprint 2 is still incomplete.

**Disposition: D00 PARTIAL / REVIEW_REQUIRED; D01 proof executed / REVIEW_REQUIRED. Sprint 2 acceptance is not complete.** This checkpoint does not admit any API, product, dependency, platform or release. SDK source commit `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. Documentation branch `docs/docc-developer-portal` has uncommitted documentation-only work. The separate qualification branch was `9b3d7ef724a4b9c4afbd24ffcc575680f83c00ca` at review; its later HTTP source and evidence must be reconciled before using this proof for any newer tree.

## D00: actual graphs and review status

A SwiftPM symbol-graph extraction completed with exit 0 on the exact staged baseline and locked graph; all 20 public product modules and the two non-product modules emitted primary graph files. The public, non-SPI count in the resulting arm64 macOS graphs is **2,559 symbols**: **513 have nonempty comments with inherited documentation suppressed** and **2,046 have none in that view**. A separate inherited-enabled extraction has the same 2,559 symbol IDs and adds comments for 277 of those symbols: **790 have direct-or-inherited emitted comments and 1,769 have none in either view**. Inherited/synthesized provenance is explicitly retained and needs review in its destination context. The counts include synthesized public members as emitted by this toolchain, not just source-written declarations. They describe this host/toolchain graph, not every platform or an API-freeze snapshot. There are 23 additional public-access symbols in the non-product MCPJSONSchemaAdapter graph; the matrix keeps them in the excluded list rather than silently counting them as product API. **Forty-one of 2,559 in-scope symbols have a source review recorded; 2,518 remain unreviewed and every review awaits independent review**; `partial` is generally a provisional direct-or-inherited comment-presence classification and `missing` denotes no emitted comment in either view, not a fully reviewed finding. The 311 entries without source locations are retained with null locations, not invented file paths.

| Product module | Public graph symbols |
|---|---:|
| MCPApps | 51 |
| MCPClient | 268 |
| MCPClientAuthorization | 108 |
| MCPClientStdio | 26 |
| MCPHTTP | 130 |
| MCPHTTPAuthorization | 62 |
| MCPHTTPClient | 23 |
| MCPInProcess | 22 |
| MCPObservability | 48 |
| MCPProtocol | 764 |
| MCPServer | 559 |
| MCPServerTesting | 44 |
| MCPServiceLifecycle | 80 |
| MCPSkills | 27 |
| MCPSkillsClient | 34 |
| MCPStdio | 103 |
| MCPTasks | 126 |
| MCPTasksClient | 45 |
| MCPTasksSQLite | 13 |
| MCPTasksTesting | 26 |

Counts by module and kind appear in `coverage-summary.json`; the full `coverage.json` retains precise IDs, kinds, access levels, declaration fragments, repository- or dependency-relative source locations when provided, availability, comment fragments, function signatures, relevant relationships, heuristic applicability and explicit review state. `coverage.py` fails on absent/empty expected module graphs, conflicting duplicates, malformed identities or unsupported major graph schema; it does not itself verify whether comments are accurate. Synthetic parser controls pass 13/13 and it has also processed the actual 22 graphs. Its parameter/return/throws checks are heuristics and their negative results need human review. The 41 reviewed records and their evidence are in `semantic-reviews.json`. Among them, the public `RequestID.integer(JSONNumber)` case accepts a number without the initializer’s `isInteger` check; a small external probe against the built modules typechecked `RequestID.integer(try JSONNumber(parsing: "1.5"))` with exit 0. The probe did not execute, and this is an API-contract finding for owner review, not a runtime or wire-path verdict. The source review also found two MCPHTTPClient error-case descriptions that do not cover the observed control flow: JSON body-limit errors are not mapped to `messageTooLarge`, and an unhandled 401/403 challenge can produce `status` without checking whether the body contains JSON-RPC. Both are static findings for owner review; no runtime outcome is claimed. Review every remaining symbol against implementation and qualified contracts, reconcile inherited/synthesized members, review platform variants and update classification/reasons before claiming semantic completion.

Static inventory and the scoped review of all 17 module landing pages and two articles are in `inventory-details.json`, `catalog-inventory.json` and `STATIC-REVIEW.md`. The local NIO and InProcess historical/current wording are evidence-reconciled there. Graph comment coverage does not replace the remaining source-backed semantic review, full broken-link/orphan audit or example builds.

## Toolchain, source and graph extraction

Mac Studio: arm64 macOS 27.3 (26C5056a), Xcode 27.2 (27B52), Apple Swift 6.4.2 (swiftlang-6.4.2.1.9 clang-2100.4.1.1); installed DocC has no `--version` option, binary SHA-256 `9159abbed3d74f40a12500c02ff7bf856bbf81fb952d86a956f56c9799facd80`. The operator authorized using the Studio and explicitly authorized running alongside unrelated active jobs. These are development-host compile/documentation results, not isolated performance or qualification evidence.

A tracked-source-only `git archive` of the pinned tree was staged outside either checkout on the Studio. Size 7,925,760 bytes; SHA-256 `e13f854be67b7e5b6fce8c4b0c99196ca6de556df456bea005482220ccbc4ed2` on both hosts. All 688 Git blob IDs and the staged file count were checked after the build. Manifest SHA-256 stayed `26c6d6cf75f2341955d3db8a20dc58f8345ab8e6910d058c0d434b196d166f27`; lock SHA-256 stayed `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`. All 27 isolated dependency checkouts matched their locked revisions and had no tracked changes. An outer `sandbox-exec` profile denied outbound networking; SwiftPM's nested sandbox was disabled on the successful retry because nested sandbox application failed in the first attempt. Only the isolated build/cache/config/security directories were used. The recorded disk guard did not trigger.

Successful command, with the exact source, scratch and cache locations recorded in the raw command receipt:

```sh
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  swift package --package-path "$STAGED_SOURCE" --scratch-path "$SCRATCH" \
  --cache-path "$CACHE" --config-path "$CONFIG" --security-path "$SECURITY" \
  --disable-sandbox --disable-automatic-resolution --skip-update \
  --disable-prefetching --jobs 2 dump-symbol-graph \
  --minimum-access-level public --skip-inherited-docs --emit-extension-block-symbols
```

For the inherited-enabled view, `swift-symbolgraph-extract` was run separately with `-minimum-access-level public -emit-extension-block-symbols` and without `-skip-inherited-docs`, against the built macOS 15 module outputs. The initial 20-module pass produced 14 successful graphs and six failures due to missing C module-map search paths; adding checkout module-map paths yielded four of the six, then a two-module retry failed for a second missing generated module map. A further retry with the two required generated maps produced both remaining graphs. All final module ID sets matched the initial graphs. Preserve all failed and successful logs; these corrections do not change source or dependencies.

The first SwiftPM invocation, without `--disable-sandbox`, failed before manifest compilation with `sandbox-exec: sandbox_apply: Operation not permitted`. Both invocations warned that `--skip-update` is deprecated. The successful retry had no other `warning:` or `error:` lines in its build stderr; its exit was 0. Preserve this failure and warning for future tooling revisions. This command compiles what SwiftPM needs to emit graphs; it did not run SDK tests or examples.

## D01: four-module real SDK proof

Real catalogs and their exact graph outputs were used for MCPProtocol, MCPServer, MCPClient and MCPStdio. Four minimal test references were added **only to copied temporary catalogs**. Conversions ran in dependency order, with `--enable-experimental-external-link-support` and `--dependency` pointing to already built archives. The successful authored symbol-link syntax includes the leading slash: ` ``/MCPProtocol/WireCodec`` `, ` ``/MCPProtocol/RequestID`` ` and ` ``/MCPServer/Server`` `. The source declarations and production catalogs were untouched. All four final conversions used `--warnings-as-errors`, exited 0 and wrote zero diagnostics. The successful archives merged using:

```sh
xcrun docc merge MCPProtocol.doccarchive MCPServer.doccarchive \
  MCPClient.doccarchive MCPStdio.doccarchive \
  --synthesized-landing-page-name 'Swift MCP SDK' --output-path Swift-MCP-SDK.doccarchive
xcrun docc process-archive transform-for-static-hosting Swift-MCP-SDK.doccarchive \
  --output-path static.doccarchive --hosting-base-path Swift-MCP-SDK
```

The parameterized `replay_docc_poc.py --source-root <staged-source> --graph-root <architecture-build-dir> --output <new-empty-output-path>` was replayed against the real graphs: all four conversions, merge and transform exited 0 with zero conversion diagnostics; all four links below were present in the replay's rendered references. It requires the already generated module `.symbolgraphs` directories and macOS `sandbox-exec`; it is not the final 20-product production pipeline.

The first DocC proof compiled and merged but produced four unresolved warnings for relative ` ``MCPProtocol/WireCodec`` `-style links. A second proof using `doc://` archive identifiers failed with "No external resolver registered" under warnings-as-errors. The third, using absolute symbol paths, passed. All attempts and outputs were preserved.

Browser verification from an HTTP server bound only to `127.0.0.1` with project path `/Swift-MCP-SDK/` confirmed the SDK landing page and four module entries; followed MCPServer → MCPProtocol/WireCodec, MCPClient → MCPProtocol/RequestID, MCPStdio → MCPServer/Server and MCPStdio → MCPProtocol/WireCodec; refreshed a symbol deep link; and searched for StdioTransport from the SDK landing page with results from multiple modules. Required route HTML/data, a nonempty `index/index.json`, and base-path asset URLs were observed. The server was stopped after verification. A direct load/refresh of a symbol page roots the navigator at that module rather than the SDK root, limiting cross-module discovery on that entry path. This remains an open UX/toolchain limitation; do not claim perfect global navigation. [Swift-DocC navigation discussion](https://forums.swift.org/t/improving-the-user-experience-at-the-documentation-archive-index/86433) describes related merged-archive navigation concerns; it does not prove the cause of this observed behavior.

Merged `metadata.json` still identifies the first input bundle (`org.swiftmcp.proof.MCPProtocol` / `MCPProtocol`), while `data/documentation.json` has the synthesized `Swift MCP SDK` collection title. The implication for direct-entry navigation requires further investigation. Source repository links were deliberately not configured in the merged site because the source repository is private. A separate network-blocked, private MCPProtocol conversion with `--checkout-path`, `--source-service github`, and a `--source-service-base-url` pinned to the baseline commit exited 0 with zero diagnostics; its ScalarText metadata points to that exact commit, `Sources/MCPProtocol/ScalarText.swift#L4`. Reader access to that private URL was not tested, and the linked probe archive is not a publication artifact. Public source-link policy remains a maintainer decision.

`archive-manifests/` contains sorted path, byte-size and SHA-256 manifests for each directory archive; their own SHA-256 identifies the exact directory contents. They do not claim byte-identical rebuilds across environments.

| Archive | Files | Content bytes | Manifest SHA-256 |
|---|---:|---:|---|
| MCPProtocol | 830 | 5,695,695 | `d60d7d7f8e5f8bb95908aa523776d26524177557c35d99a10b38406013e2c55d` |
| MCPServer | 652 | 4,832,662 | `fc9000850cf2576249abb60eccc22558a2270db8b9c084848223e86a92515500` |
| MCPClient | 345 | 2,919,478 | `07855b019f705a58e872acf311f120be272f7223e8cf9dedeb87717eaeff4317` |
| MCPStdio | 168 | 1,770,229 | `2bd894609813eba167cf824f3c33547b1821f0b75ae5302a6afc00b0a837b66f` |
| Swift-MCP-SDK merged | 1,837 | 10,720,185 | `6bf87f43100730eab6fad74e049a14b1dc15e0f4d1b73ad741420b6274f8e11d` |
| static | 3,621 | 13,676,273 | `25ef6ce3873977294ffed0fc3560bbda3709062e21c6121c2520ae22728a9a2e` |

Private local raw evidence: `sdk-symbolgraphs.tar`, 4,413,440 bytes, SHA-256 `518fd50768162a9bb74f27a8617db84340cf9df02b8606c8a2d0b02d46a280a0`; `sprint2-command-evidence.tar`, 1,402,880 bytes, SHA-256 `4c722e4eed102e302f4667ea0277f52d3cd05f4be81d81be90b29220b92b95be`; `docc-static.tar`, 17,838,080 bytes, SHA-256 `1bf445c3368ac742ac580564d18faf05af49238cda90311c315a515206ad8e0c`. `inherited-symbolgraphs.tar`, 4,567,040 bytes, SHA-256 `195b66df66fa3a251765a270945b251cba110f34cfb23fcf2e4efc0d9cb26f32`, contains the 20 inherited-enabled graphs; `inherited-attempts-evidence.tar`, 133,120 bytes, SHA-256 `96d08f96ae9dd4bb1c6739e0088fce98545a750137688ef0952dac9f1e7ae47c`, retains the direct-extractor failure/retry logs. `source-link-probe-evidence.tar`, 20,480 bytes, SHA-256 `366d1248761edf5dca684420504cdc94893a2294bed80e0e4f47dbb8f489e4ae`, retains the private source-link diagnostic and ScalarText metadata. `sprint2-followup-evidence.tar`, 51,200 bytes, SHA-256 `53b494b9caa419bc95310abd0fe287099aabda4c8d98aba2ecfd57652fd3906b`, preserves the DocC replay and compile-only probe. The archives remain under the local private temporary evidence directory and Studio scratch; they are not checked-in binaries or publication artifacts. Sprint 1's warning-producing and corrected synthetic attempts remain untouched.

## Next

Finish symbol-by-symbol semantic review, including missing/inherited/synthesized and platform-specific symbols, then independently review D00. Investigate or explicitly disposition the direct-entry navigation limitation and source-link policy before declaring D01 accepted. Only after D00/D01 independent review should Sprint 3 begin D02 inline comments and D03 conceptual articles; HTTP shutdown production source remains owned by qualification. No docs PR before integration admission/merge; no Pages publication, settings change or release is authorized.

## Reproducing the recorded reports

With the two retained graph archives extracted to separate directories, the coverage matrix is regenerated with:

```sh
python3 Docs/Documentation/coverage.py "$DIRECT_GRAPHS" \
  --inventory Docs/Documentation/inventory.json \
  --source-root /private/tmp/swift-mcp-docc-s2.Y3i7zGX1/source \
  --dependency-root /private/tmp/swift-mcp-docc-s2.Y3i7zGX1/attempt.bRz5iP2v/build/checkouts \
  --source-tree e7b829c11512b7090e9e4f0be3cb0b51e3f3949b \
  --reviews Docs/Documentation/semantic-reviews.json \
  --inherited-graph-directory "$INHERITED_GRAPHS" > coverage.json
python3 Docs/Documentation/summarize_coverage.py coverage.json > coverage-summary.json
PYTHONDONTWRITEBYTECODE=1 python3 Docs/Documentation/test_coverage.py -q
```

The `--source-root` and `--dependency-root` values are the original paths encoded in these graph files, not paths that must exist for replay. They normalize emitted file URIs. The detailed product and catalog inventories are reproduced by `python3 Docs/Documentation/inventory_details.py` and `python3 Docs/Documentation/catalog_inventory.py`. The DocC proof runner requires a **new, nonexistent** output path, as its output contains preserved attempt logs and must not overwrite an existing archive.

Final integrity recheck: all 688 staged source blobs and all 27 isolated locked dependency checkouts still matched; dependency tracked files were clean. The original qualification checkout remained on its own branch and acquired concurrent uncommitted work after the initial observation. None of those changes was used or modified. The original non-qualification checkout's pre-existing untracked paths also remained untouched.
