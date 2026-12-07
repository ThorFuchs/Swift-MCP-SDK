# Sprint 4 — bounded authoring and hosting checkpoint

Status: `REVIEW_REQUIRED`, not admission. D00 scoped baseline and D01 compiler/archive architecture are available for scoped review. D01 publication hosting is a **local source-patch candidate**, not an official release; renderer security and D05 publication remain `HOLD`. D02-A0 is a bounded documentation-only pilot, not D02 completion or API freeze.

## Identity and evidence custody

- Source baseline: `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. Starting documentation closure: `d402749c38c93a4c5582fb3fa7dcbabaa8a6e3af`, tree `520564beb02d868df36377abb626e05fadc9b85a`.
- The user authorized private transfer; the exact D00 review branch at `d402749...` was pushed to the existing repository after its GitHub metadata confirmed private visibility. No PR was opened. See [private review branch](https://github.com/ThorFuchs/Swift-MCP-SDK/tree/docs/docc-developer-portal/Docs/Documentation).
- The historical matrix, its 2,559-entry ledger, review packet and four proposed classifications remain intact; see `SPRINT4-D00-DECISIONS.md`.
- The local official-renderer **comparison copy** at `/private/tmp/swift-mcp-render-closure-local.nXuyYccE/static.doccarchive` was accidentally overlaid during a transfer. It is a mixed, invalid test copy and must not be used as evidence. It has not been deleted or relabeled. The untouched original Studio archive was rehashed to the prior canonical manifest SHA-256 `1a3f8ff255657ce383f5a929c080b976d30789ed6af405dc3180e1a4154c18d3`; the earlier source graph/archive evidence and committed manifests remain intact. Fresh candidate copies were placed under `/private/tmp/swift-mcp-sprint4-browser.LukA1uzh`.

## D01-H1/H2/H3 — renderer and static hosting

The current official upstream `src/App.vue` still used `$route.path` for Skip Navigation at inspection. The isolated proposal `SPRINT4-evidence/renderer-proposal.patch` is based on official renderer commit `c215689a67cec9742b7253befbd650b0d47973ea`; it is a reviewable source patch and tests, not an installed Xcode modification, maintained fork, dependency update, upstream submission or publication approval. It uses `$router.resolve` with the current route and query and `#app-main`. It also supplies the searched navigator root to the Quick Navigation label, leaving search inputs and matching unchanged. For explicit custom quick-navigation nodes it leaves the generic label unless an explicit placeholder is supplied.

- Skip-link regression RED: 2 new cases failed against the original source (root and `/Swift-MCP-SDK/`), exposing dropped query parameters as well as the project prefix. GREEN: App plus original navigator suites 44/44 tests.
- Search-scope label regression RED: expected root `swift`, received page technology `FooTechnology`. GREEN: App, original navigator and layout suites **72/72**; focused ESLint exited 0. Existing upstream navigation tests are included.
- The final source proposal, lock, diagnostics and raw compressed RED/GREEN logs are in `SPRINT4-evidence/`. The package lock remains SHA-256 `93a4abd2ef1af4537fcc320d38d3f0af6f9f01a33dd27505670c86e219f51020`. The reviewable zero-context patch SHA-256 is `878e165b6684cee46296297d3b91d8821af1f2727995530718d79afc8cce8493`; it replayed to identical source and tests. The original context-rich patch used for the sandbox replay remains byte-preserved as `renderer-proposal.original.patch.gz`, with decompressed SHA-256 `ddd5beafc0977713b2b028af8f5a6b5248b2e048ceafb4c6bd193cf8c0c99029`.
- An additional fresh replay applied that exact patch to the pinned source and reran all 72 tests and the build with an empty inherited environment, outbound networking denied and reads under `/Users` denied. All passed. Its 50-file renderer output matched the earlier candidate byte-for-byte under a sorted relative-path/hash manifest SHA-256 `2dfc80dfd3356f19c34ac8092aff6a4336754c9927128e5d25826312fed0250b`. This is a scoped two-build observation, not an upstream artifact or dependency-security admission. Earlier builds were network-denied during build but did not have this additional user-home read restriction.
- The four-module DocC replay used the original MCPProtocol, MCPServer, MCPClient and MCPStdio graphs, `DOCC_HTML_DIR` pointing to the patched candidate, the recorded `replay_docc_poc.py`, and base path `Swift-MCP-SDK`. Four conversions, merge and static transformation exited 0; conversion diagnostics were empty. Canonical per-file manifest hashes: MCPProtocol `ec655e8a28a756933266ef601603c0474db5b465d277aad2ba2b913df8078b82`, MCPServer `94b1050182477fb5d3d91acde1d86f8e692458d4a6be554d00c63869ad3a1350`, MCPClient `9b68571f3c1eef9fa3c46138c4be520adcbf6f7b4fe1ef7fa3212a6b513d027a`, MCPStdio `d1d3ca5eba457b3f7788dcc859a92b4bb9d21a723547812c9a2f004b19e5d2ed`, merged `4720585c3b7101060883f9a52201248ab4e50ceffe8fdc598db1dc6968a7019e`, static `7cba5a55ed059715b2d87a41d17ea8e0a0bb9f776ee3a9d1b16560d0ee0d5fe5`.

`assemble_docc_site.py` copies a static archive to a **new** output directory and supplies an HTML root entry with title, prefix-relative redirect, icon and fallback link. The original root shell is saved as `docc-original-root.html`. A file-by-file comparison showed every other DocC file byte-identical to the source archive, and the original source archive was not modified. The first entry candidate produced a browser request for `/favicon.ico` and 404; the later entry explicitly points to `./favicon.svg`. Its fresh-port server log contains 19 GETs, no outside-prefix request and no 4xx/5xx. This is a finite scenario, not an exhaustive crawler result.

In-app browser on loopback: both `/Swift-MCP-SDK` and `/Swift-MCP-SDK/` reached the package landing page. Direct entry and hard reload of four module pages and four representative symbol pages preserved the package root, selected page and four sibling modules after collapsing the active branch. The four requested cross-module links, back/forward and cross-module Quick Navigation worked. The label now says `Search for symbols in Swift MCP SDK`, while search still returned Server and ServerDescription across modules. On project-hosted nested WireCodec, Tab/Enter preserved `?language=swift&example=a%20b` and selected `#app-main`; the next Tab focused a link within main. A root-hosted MCPStdio page also preserved its query and reached a next Tab stop within main. The old renderer remains the negative control. A final inspected page had no browser console errors/warnings. The main target itself does not receive DOM focus on the observed symbol page; the next keyboard stop is within it, which is the observed equivalent navigation, not a claim of direct focus. More browsers, assistive technologies, content and real GitHub Pages remain untested.

## D01-S — documentation-tooling security

`SPRINT4-evidence/renderer-security-review.json` records all 95 npm-audit package findings with lockfile node/version, direct/transitive relationship, install-script marker, linked advisories, GitHub-published NPM affected ranges and first patched versions where supplied, webpack resource/loader evidence, unknown reachability and a HOLD disposition. The 147 unique GHSA records were queried read-only from GitHub; no lock was changed. The raw original audit remains in `closure-renderer-evidence/`.

The webpack report was generated from the skip-link-only candidate using the same dependency lock; the later scope-label candidate was not separately profiled. It observed five audited packages as emitted browser resources: `portal-vue`, `vue`, `vue-i18n`, `vue-resize` and `vue-virtual-scroller`. This demonstrates why `devDependency` does not mean absent from the shipped browser code. It does **not** prove that any vulnerable function is reachable or that other modules are absent; loader, dynamic path and optimization limitations remain. Vue 2.7.16 is a devDependency but its runtime is emitted. Vue-i18n 8.28.2 is emitted, and its reported high-severity advisory has no patched 7.x/8.x version in the retrieved range; compatible remediation is unverified. The four critical audit packages were not observed as emitted browser resources in this report, but possible build/test execution has not been ruled out. Cross-spawn's critical advisories describe Windows paths; the tested build host was macOS, not a general Windows disposition. No advisory is accepted or waived.

Installation used `npm ci --ignore-scripts`; the later credential-isolated replay did not access the network and denied user-home reads. Individual vulnerable call paths, compatible upgrades, supply-chain and license dispositions remain open. No `npm audit fix` was run and no dependency was upgraded. Public publication stays `HOLD` pending independent security review and a supported official renderer disposition.

## D02-A0 — MCPProtocol pilot

The user ratified the RequestID documentation contract: the JSON initializer validates the JSON category, mathematical integrality and string byte limit; direct case construction leaves those invariants with the caller; `value` does not revalidate. Documentation comments were added only in `Sources/MCPProtocol/ScalarText.swift` and `Sources/MCPProtocol/RequestID.swift`. After removing only `///` comment lines, each file was byte-identical to the starting source. File SHA-256 values are respectively `3bd67af17966c49bc20d78beb5cdd30a80d00c2af05eb3a836d41f298c0a0a7d` and `85e0133743d58bfbaf1bf234ed4d5100f15edb067ae07734f8141a0851b670ff`.

The proposed overlay changes seven SDK-authored symbol classifications: ScalarText `description`, `init(_:)`, `==(_:_:)`, `hash(into:)`; RequestID type, `init(_:maximumUTF8Bytes:)`, and `value`. ScalarText type was already documented. The two RequestID cases share one Swift declaration and remain individually `missing`; the overview describes both, but it does not manufacture case-level graph comments. Synthesized `!=` remains partial. `SPRINT4-evidence/pilot-coverage.json` records exact identifiers and review status. Combined with the unratified four-entry audit overlay, the **proposed** counts are 10 documented, 774 partial, 1,766 missing and 9 contradictory; the historical matrix is unchanged.

On the authorized Studio (macOS 27.3 26C5056a, Xcode 27.2 27B52, Swift 6.4.2), the two-job offline `swift build --target MCPProtocol` passed in a new copied source/scratch workspace, using `--disable-automatic-resolution --disable-prefetching --disable-sandbox` inside an outbound-network-denying sandbox. A real `swift-symbolgraph-extract` public graph passed, as did `swiftc -typecheck` of `examples/ProtocolValues.swift` and `docc convert --warnings-as-errors`; diagnostics were empty. The new graph SHA-256 is `64bc5fd6e52cf59cea8376afc5f1d65b8b9ae786cd0ab5d95f3c3e33b2ccc270`. When the old built module was extracted with the **same** extractor/options, all 764 graph identifiers, kinds, accessibility, declarations, signatures, availability and relationships matched. An initial comparison against the older SwiftPM-generated graph produced 12 declaration/signature-fragment representation differences; the like-for-like extraction eliminated them. The 764 count includes that module's graph entries, not 764 unique SDK-authored declarations.

The source uses one inline Swift example and `examples/ProtocolValues.swift` contains that example plus RequestID use; it was type-checked, not executed. Browser review of ScalarText, RequestID and the RequestID initializer showed the new summaries, contract, parameters and errors. A separate read-only agent independently reviewed both source files and found no source-semantic contradiction; it had shared conversation context and did not provide blind or maintainer acceptance. The four-module renderer proof still uses the **baseline** graph; the pilot's updated graph was separately rendered as MCPProtocol, not integrated into a new 20-product portal.

## Current drift and remaining gates

At the last read-only check, remote integration head was `aeeb3343d078fb8cc5e8c7bb35b1380e9efc938b`, tree `0ef0bc981e49b1ff19a05e15fe79080099116ec2`; its local qualification branch was simultaneously at `2c1cea366717be4e0d5980284d42e5d3b897c79b`, tree `296abb59a41f1f0a8ac1d1f65a829329e49de98d`. Those refs can advance independently. A read-only local baseline comparison showed production Swift changes only in `Sources/MCPHTTP/HTTPTransport.swift` and `Sources/MCPHTTP/HTTPEventLoopOwner.swift` at that observation. No qualification worktree, HTTP source, root package manifest, root lock or runtime dependency was modified here.

Reconcile against the eventual approved integration source and dependency graph, regenerate changed/affected module graphs, re-review changed symbols and rebuild before any transplant. Obtain owner/independent review of the pilot and renderer patch; establish a supported official renderer route and complete individual advisory reachability/compatibility decisions before public deployment. Re-run the final hosted artifact on the selected publication source. No Pages activation, repository-visibility change, public mirror, PR, merge or release is authorized by this checkpoint.

Source custody recheck: the first 688-blob verifier attempt reported two mismatches because it followed Git symbolic links and hashed their targets; that failed result was retained. A corrected check hashed symlink target text for mode `120000` and found **zero mismatches and zero extra files** across all 688 staged source blobs, with only the two reviewed documentation files compared against their new blob identities.

## Replay commands

Paths are the isolated evidence directories on the authorized Studio. The pilot source was a tracked-source copy of the baseline with the two reviewed comment files staged into it; it was not the qualification checkout.

```sh
P=/private/tmp/swift-mcp-docc-sprint4-pilot.GioQp0AZ
SDK=$(xcrun --sdk macosx --show-sdk-path)
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  swift build --package-path "$P/source" --scratch-path "$P/build" \
  --cache-path "$P/cache" --config-path "$P/config" --security-path "$P/security" \
  --disable-sandbox --disable-automatic-resolution --disable-prefetching --jobs 2 \
  --target MCPProtocol
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  xcrun swift-symbolgraph-extract -module-name MCPProtocol \
  -I "$P/build/out/Products/Debug" -target arm64-apple-macosx15.0 -sdk "$SDK" \
  -output-dir "$P/graphs" -minimum-access-level public -skip-inherited-docs \
  -emit-extension-block-symbols
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  xcrun swiftc -typecheck -target arm64-apple-macosx15.0 -sdk "$SDK" \
  -I "$P/build/out/Products/Debug" "$P/ProtocolValues.swift"
sandbox-exec -p '(version 1)(allow default)(deny network-outbound)' \
  xcrun docc convert "$P/source/Sources/MCPProtocol/MCPProtocol.docc" \
  --additional-symbol-graph-dir "$P/graphs" --fallback-display-name MCPProtocol \
  --fallback-bundle-identifier org.swiftmcp.pilot.MCPProtocol \
  --no-transform-for-static-hosting --warnings-as-errors \
  --diagnostics-file "$P/docc.diagnostics.json" --output-path "$P/MCPProtocol.doccarchive"
```

Raw stderr and earlier check results are preserved in `SPRINT4-evidence/`. All four native commands above returned 0 on the actual run.

The renderer replay used the 72-test command `npm run test:unit -- --runInBand tests/unit/App.spec.js tests/unit/utils/navigatorData.spec.js tests/unit/components/DocumentationLayout.spec.js`, followed by `npm run build`. For the isolated replay these ran under `env -i` with only the pinned Node bin/system PATH, task-specific `TMPDIR`, npm cache/userconfig and update-notifier settings, with `sandbox-exec -p '(version 1)(allow default)(deny network-outbound)(deny file-read* (subpath "/Users"))'`. The local assembly and overlays can be repeated with `python3 Docs/Documentation/assemble_docc_site.py --archive <static.doccarchive> --output <new-path>` and `python3 Docs/Documentation/sprint4_pilot_coverage.py --graph <new-MCPProtocol.symbols.json>`. `sprint4_renderer_security.py --help` describes the five retained inputs for regenerating the conservative package-level security inventory.

The assembly guard rejected an output nested inside its source archive with exit 2, as intended. The first wrapper attempt itself exited 1 after the rejection because zsh reserves the variable name `status`; the retry used `assembly_exit` and passed. No source archive output was created by either negative check.

Additional bounded security observations: the emitted `vue.runtime.esm.js` file had no literal `parseHTML` function or call match, and a source search of the renderer's `src/` and `app/` found no direct `mergeLocaleMessage`, `mergeDateTimeFormat` or `mergeNumberFormat` calls. These observations narrow review leads but do not establish transitive call-path absence, an exploitability result, or a waiver. The complete package inventory deliberately keeps reachability and upgrade compatibility `NOT_ASSESSED`.
