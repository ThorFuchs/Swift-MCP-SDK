# Sprint 2 renderer closure evidence

Status: **D01 HOLD**. The official upstream navigation fix resolves the reproduced missing-package-root regression in the real four-module proof, but this exact upstream renderer introduces a broken project-site Skip Navigation link. The project-site root also renders blank for both old and new templates. Neither renderer is qualified for publication. Independent review and Control Tower admission remain outstanding.

## Provenance and command receipts

- SDK baseline `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`; the native symbol graphs and staged source were reused without native recompilation.
- Studio: arm64 macOS 27.3 build 26C5056a, Xcode 27.2 build 27B52, Apple Swift 6.4.2; DocC SHA-256 `9159abbed3d74f40a12500c02ff7bf856bbf81fb952d86a956f56c9799facd80`. Xcode renderer `usr/share/docc/render/js/documentation-topic.f9ed709f.js` SHA-256 `660cbb147dd74f70e145f7c933e5482d0ccceb21730332ec7955b146fdd18c0f`, byte-identical to the original proof. The old browser negative control confirms its missing-root behavior; version numbers alone did not establish fix presence.
- Official fix [swift-docc-render PR 1032](https://github.com/swiftlang/swift-docc-render/pull/1032), source commit `c215689a67cec9742b7253befbd650b0d47973ea`, tree `614cc2dc936d91b6399c1e2251e7474671fa2d34`. The official prebuilt artifact repository's most recent observed commit was `7546141b16075cdf83a22aff35d60504baae30f8`, dated 2026-07-20, before the upstream fix; a fixed official artifact was not demonstrated. This is an exact official source build, not a local renderer fork.
- Source lock `package-lock.json` SHA-256 `93a4abd2ef1af4537fcc320d38d3f0af6f9f01a33dd27505670c86e219f51020`; official Node v22.17.0 Darwin arm64 archive SHA-256 `615dda58b5fb41fad2be43940b6398ca56554cbe05800953afadc724729cb09e`, matched to Node's HTTPS `SHASUMS256.txt` (no independent signature validation claimed); npm 10.9.2. Renderer license SHA-256 `167beb36f181bd163c93c6feb45c68e5f9462fe1af55b278f7bfd1df20e673a3` (retain upstream `LICENSE.txt` with artifact in any future distribution). Upstream sources, lock and build remain in Studio `/private/tmp/swift-mcp-docc-render-closure.ReUn3HWE`; no runtime dependency changes.
- Initial Node download attempt exited 1 because remote zsh expanded the unquoted `=https`; the source fetch succeeded. The retry explicitly used bash and quoted curl's `--proto '=https'`, exited 0, and verified the downloaded archive. No initial evidence was overwritten.
- In the isolated source tree, `npm ci --ignore-scripts` exited 0 with 1,356 packages; no lifecycle scripts ran. `npm run test:unit -- --runInBand tests/unit/utils/navigatorData.spec.js` exited 0: 16/16 tests, including both official sole-root regression tests. `npm run build` exited 0. Renderer output `documentation-topic.a9ae3e1c.js` SHA-256 `b3aff5a1c594e1e0212db5f186f8d5b2c3d3b8edafb8d1cbc9131604ba525dec`; renderer `dist` sorted path-and-hash listing SHA-256 `a316b82766d479162971baedeb1af3b5b433f03d531526ea1a738b659c19ba4a`. This is a pinned-input build, not a claim that two independent builds produced byte-identical assets.
- A lockfile-only `npm audit --json` exited 1 and reported 95 advisories (10 low, 52 moderate, 29 high, 4 critical) at audit time, across this documentation-only dependency tree. The install also reported deprecated/EOL packages including Vue 2.7.16. An advisory count is not an exploitability assessment. Security owner review and a publication-tooling disposition remain necessary; do not silently update the pinned upstream lock or treat this as SDK runtime exposure.
- The operator explicitly authorized overlap with active jobs. Disk was checked before work and guarded during install, tests, build and DocC replay against an 8 GiB minimum. Other jobs caused the free-space figure to vary; no reservation or performance isolation is asserted.

The supported external-template mechanism is documented in [Swift-DocC contributing guidance](https://github.com/swiftlang/swift-docc/blob/main/CONTRIBUTING.md). The retained runner was invoked on the Studio, with the original staged source and graphs, as:

```sh
export DOCC_HTML_DIR=/private/tmp/swift-mcp-docc-render-closure.ReUn3HWE/source/dist
python3 /private/tmp/swift-mcp-docc-render-closure.ReUn3HWE/replay_docc_poc.py \
  --source-root /private/tmp/swift-mcp-docc-s2.Y3i7zGX1/source \
  --graph-root /private/tmp/swift-mcp-docc-s2.Y3i7zGX1/attempt.bRz5iP2v/build/out/Products/Debug/arm64 \
  --output /private/tmp/swift-mcp-docc-render-closure.ReUn3HWE/upstream-proof
```

The runner invokes native `xcrun docc convert` for each copied catalog, in dependency order, with warnings as errors and explicit dependencies; `xcrun docc merge` synthesizes `Swift MCP SDK`; `xcrun docc process-archive transform-for-static-hosting` uses `--hosting-base-path Swift-MCP-SDK`. All six commands exited 0; each module diagnostics JSON has an empty diagnostics array. Exact argv and logs are in `closure-renderer-evidence/commands.json` and adjacent files. Outputs and original attempts remain in isolated temporary evidence, not the SDK source tree.

| Archive | Files | Bytes | Canonical manifest SHA-256 |
|---|---:|---:|---|
| MCPProtocol | 830 | 5,696,990 | `abb64b18906bec8f5c699d2d097c64cf3a5499c9728185acbc09a04bc336accf` |
| MCPServer | 652 | 4,833,955 | `b55de53dcfc6bdece1334cf632bf95334aff1a44028fa8ff93a4f8d5c4dc7b74` |
| MCPClient | 345 | 2,920,773 | `628c8d3d19a9b3e5b1dc6c6ab3986cb82402cdc31b74d8768e49bf3ae59cfce1` |
| MCPStdio | 168 | 1,771,523 | `398c1e053855f631b8f1701453ce09c8ba5ec52e003692a2a83339116f780ead` |
| Merged | 1,837 | 10,721,480 | `f7273296d52ea6069bce8a136a7f518a6c205d53fc317073a093b449d8854d7e` |
| Static | 3,621 | 13,643,672 | `1a3f8ff255657ce383f5a929c080b976d30789ed6af405dc3180e1a4154c18d3` |

Manifest hashes are SHA-256 of UTF-8 compact sorted-key JSON arrays of sorted per-file `{path,size,sha256}` objects. Full manifests are retained; they are not tar hashes and cannot be compared directly to earlier manifest-hash formats.

## Browser regression results

Test: in-app browser, local loopback static HTTP servers using the actual `/Swift-MCP-SDK/` path, original and candidate proof archives served separately. Direct navigation used the pre-rendered routes, not an SPA rewrite. On each direct module and representative symbol entry, the browser reported the expected current page and `Swift MCP SDK` root. After collapsing the expanded active branch, all four sibling modules were visible; the same was observed after hard reload of four nested symbol pages. The original renderer on direct `MCPProtocol/WireCodec` displayed `MCPProtocol` as root and did not retain the package root (negative control). Candidate `WireCodec`, `Server`, `ServerDescription` and `StdioTransport` pages rendered and retained root and correct current-page announcements. Virtualized sidebar rows may require collapsing the active module before all siblings are simultaneously visible.

The actual package landing route `/Swift-MCP-SDK/documentation` rendered `Swift MCP SDK` and four product links. `/Swift-MCP-SDK/` rendered a blank page in both original and candidate, so the intended target URL still needs an independently reviewed entry/redirect strategy. Direct module entry passed for MCPProtocol, MCPServer, MCPClient and MCPStdio. Following the four actual proof links passed: MCPServer → WireCodec; MCPClient → RequestID; MCPStdio → Server; MCPStdio → WireCodec. Browser back and forward, and hard reload of a nested symbol, retained the expected pages and root. Quick Navigation returned and opened a Server result across modules, although its prompt misleadingly said it searched MCPProtocol. Browser console reported no warnings/errors on the final inspected page; this is not a complete network-asset audit.

**Blocking regression:** on `/Swift-MCP-SDK/documentation/mcpstdio/`, the candidate rendered Skip Navigation as `/documentation/mcpstdio/#app-main`, dropping the hosting prefix. Clicking it navigated to that root-host path and returned HTTP 404. The same incorrect href pattern was observed on the four sampled symbol pages after reload. The original archive's corresponding skip link retained `/Swift-MCP-SDK/`. The pinned upstream `src/App.vue:17` builds the link from `$route.path`, which is consistent with the observed omission under a base path; root cause is not certified beyond this evidence. Do not patch generated JavaScript or claim this is fixed by the navigator PR. Obtain an officially fixed, pinned renderer or another supported solution and repeat the matrix, including keyboard accessibility, assets, search labeling, root redirect and all links. Browser-level checks so far do not establish all pages, viewport sizes, browsers, or public hosting behavior.

## Drift

A read-only GitHub comparison on 2026-12-07 found integration head `8f579b02e572ffd9b6b8703a822cc839a5edf779`, 13 commits ahead of the pinned baseline. The production Swift files changed in that comparison are `Sources/MCPHTTP/HTTPTransport.swift` and `Sources/MCPHTTP/HTTPEventLoopOwner.swift`; qualification tests, release evidence, product-readiness documentation and tooling also changed. This does not transfer the old review or build to the new head. The future-candidate reconciliation plan is in `closure-review-packet.md`.

For exact custody, `closure-renderer-evidence/upstream-renderer-build.raw.log.gz` decompresses to the original build log, SHA-256 `b23167b4ca97a44756b53dfc9c4f519c31d96b041f3c92253a6dcef941fc0bc2`. The adjacent plain-text copy trims line-end whitespace for review and Git whitespace checks; the raw log on the Studio is unchanged.
