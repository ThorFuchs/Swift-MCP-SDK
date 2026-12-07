# Developer portal audit — preliminary D00 and D01

Status: **INCOMPLETE / CODEX_READY + OPERATOR_REQUIRED + REVIEW_REQUIRED**. This is a starting inventory, not D00 or D01 acceptance. Subject: commit `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. The integrated branch advanced to `07317eece78f15de8556014744905e3261329338`; its four changed paths are HTTP implementation/tests, so this audit does not assert current HTTP semantics.

## Inventory

Static inspection of the literal package manifest and target-local filesystem identifies 20 library products and 22 source targets. Internal non-product targets are `MCPJSONSchemaAdapter` and `MCPSkillsFormat`. There are 17 target-local DocC catalogs containing 19 Markdown files: 17 module landing pages and two additional articles. No `.tutorial` files or other catalog assets were found. Three public products lack catalogs: `MCPClientAuthorization`, `MCPHTTPClient`, and `MCPInProcess`. `Examples/` has three standalone SwiftPM packages: StdioServer, HTTPServer and InProcessClient. These counts do not establish example correctness or link resolution.

Symbol graph extraction has **not run**. All exported-symbol counts, classifications and coverage percentages are unknown; neither file counts nor comments are substitutes. `coverage.py` produces a provisional per-symbol review queue once graphs exist: a comment is `PARTIAL`, not `DOCUMENTED`, until reviewed for accuracy and usefulness. An absent comment is provisionally `MISSING`. It does not assess semantics, references, inherited documentation or completeness of the input graphs. Review and reconcile extensions, synthesized symbols, platform-specific APIs, protocol requirements and graph identities before claiming coverage. `NOT_PUBLIC / NOT_IN_SCOPE` applies to the two non-product targets as independently published products, not automatically to public APIs exposed through other products.

## Findings and prioritized backlog

1. **CONTRADICTORY — HTTP source context.** `Sources/MCPHTTP/MCPHTTP.docc/MCPHTTP.md` refers to each consuming host declaring a local NIO candidate; the integrated root `Package.swift` declares a versioned upstream `swift-nio` requirement. Determine the historical scope and update the landing page against exact current evidence. Its shutdown discussion also needs the explicit SD-F02/SD-F03 qualification context: `Docs/Migration/FirstIntegration/SHUTDOWN-CLOSURE-REVIEW.md` records PARTIAL and HOLD. Do not edit `Sources/MCPHTTP/HTTPTransport.swift` until the qualification owner releases it.
2. **CONTRADICTORY — InProcess status wording.** The `Package.swift` target comment says internal and awaiting source review; `Docs/Release/PRODUCT-READINESS.md` describes a narrowly admitted public development product, not API/platform/dependency/release admission. Reconcile documentation without changing the manifest or silently expanding admission.
3. **MISSING — product reference roots.** Add reviewed catalogs for the three product modules above after the graph/link proof.
4. **PARTIAL — existing reference.** Seventeen module pages exist; their actual symbol links, full API comment coverage, article correctness and examples have not been comprehensively checked. For example, HTTP's unqualified lifecycle wording needs current evidence. Review public declarations against implementation and accepted tests, including concurrency, lifetimes, error handling, security, persistence and resource bounds.
5. **MISSING — integrated navigation and tutorials.** Existing target catalogs do not establish a single portal root or demonstrate cross-module reference resolution. Map and validate links and assets, including orphaned pages.
6. **PARTIAL — runnable examples.** Three example packages exist; none was built or checked in this audit. Preserve their historical exact-tree/platform caveats; do not promote path-based development witnesses into versioned-consumer or release admission.
7. **MISSING — quality/publication pipeline.** Create the 20-product archive build and diagnostic/link/coverage/example gates only after D01 succeeds; choose authorized runners, pin workflow actions, protect deployment, and perform public-content review. Never enable Pages or deploy without a separate maintainer decision.

## Proposed information architecture

A synthesized SDK root should link to Getting Started (installation, product/platform/status matrix, first client/server and transport selection), Architecture and Concepts (wire model, lifecycle, identity, concurrency, limits, Tasks, storage, Skills/Apps and observability), Developer Guides (transport, authorization, tasks, persistence, platform integration and testing), API Reference (20 product roots), and Security / Compatibility / Migration (version-specific contracts and release notes). Treat this as a proposal until real DocC links, build output and source contracts are verified. No released SDK is claimed.

## D01 tooling observations

Host: arm64 macOS 27.3 (26C5035r); Xcode 27.2 (27B48); Apple Swift 6.4.2 (swiftlang-6.4.2.1.9, clang-2100.4.1.1). The installed `docc` lacks a `--version` option; its binary SHA-256 is `c0e136d7bcbb8e4631538b96564e9dfc569c23750227fd34619fd469f5a4dbce`. `xcrun docc merge --help`, `xcrun docc convert --help`, and `xcrun docc process-archive transform-for-static-hosting --help` identify the supported interface.

A minimal **synthetic article-only** smoke test built two unrelated catalogs with `xcrun docc convert <catalog> --fallback-bundle-identifier <id> --fallback-display-name <name> --no-transform-for-static-hosting --warnings-as-errors --output-path <archive>`; `xcrun docc merge <A.doccarchive> <B.doccarchive> --synthesized-landing-page-name 'Swift MCP SDK' --output-path <merged.doccarchive>`; and `xcrun docc process-archive transform-for-static-hosting <merged.doccarchive> --output-path <static.doccarchive> --hosting-base-path Swift-MCP-SDK`. The resulting files include `documentation/index.html`, `documentation/a/index.html` and `documentation/b/index.html`; the base path occurs in generated HTML. The first attempt used malformed inline Metadata and produced warnings; a second attempt used multiline Metadata and passed with warnings as errors. Neither test represents SDK modules, cross-module symbols, browser search/navigation, refreshed deep links or a validated deployed site. Both temporary attempt directories were preserved.

`swift package dump-symbol-graph --help` identifies `--minimum-access-level public --skip-inherited-docs --emit-extension-block-symbols`; these options still require verification on real graphs. A preliminary SwiftPM help invocation attempted manifest loading and failed due to sandbox restrictions on its build/cache directories; it was not a build or symbol extraction.

## Safety and next actions

The shared volume had approximately 2.6 GiB free when first checked and later 13 GiB; these observations are not an operator reservation. The project requires an operator to confirm host, runner availability, active processes and real free storage before a heavy native run. Do not overlap the qualification work or reuse its build products as unverified baseline evidence. Obtain that confirmation, then generate exact-baseline graphs with an isolated scratch/cache directory and locked graph; complete semantic classification and D00. Build the actual MCPProtocol, MCPServer, MCPClient and transport archives, resolve cross-module references using the installed `--dependency` external-link support as appropriate, merge, transform and test in a browser. Preserve command outputs and failures. Do not edit package dependencies or lockfile for tooling.

GitHub confirms the repository is private. GitHub's Pages documentation says private-source Pages requires an eligible Pro, Team or Enterprise plan and warns the site may be public. The actual account entitlement, access policy, public-content decision, approved runner and protected environment remain unverified. No Pages settings were changed. No PR is authorized until the integration baseline has been admitted and merged, followed by a documentation-only rebase/transplant and rebuild.

## Sprint 2 update

See [STATIC-REVIEW.md](STATIC-REVIEW.md) for the evidence-backed NIO and in-process status reconciliation, per-catalog review queue, source drift and authorized-Studio preflight. It supersedes the earlier open questions above; D00/D01 remain incomplete until real graphs and the SDK DocC proof are reviewed.

## Graph and DocC execution update

Actual graph counts, the four-module proof, browser results and open semantic-review and navigation findings are recorded in [D00-D01-CHECKPOINT.md](D00-D01-CHECKPOINT.md). Earlier NOT_RUN statements above describe the static preflight.
