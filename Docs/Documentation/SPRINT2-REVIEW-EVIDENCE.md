# Sprint 2 semantic-review continuation evidence

Status: `CODEX_READY` review records prepared; `REVIEW_REQUIRED` for independent review and inheritance rendering; D01 direct-entry navigation remains `HOLD` pending a supported solution or a separately decided renderer strategy. No D02 authoring, PR, publication, source qualification or release admission follows.

Repository: `ThorFuchs/Swift-MCP-SDK`; worktree branch `docs/docc-developer-portal`; source commit `bc6c466071b39dcaac882942649c2581d29aacba`; source tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. The original qualification checkout was not modified. Candidate source identity is unchanged; documentation artifacts are uncommitted under `Docs/Documentation/`.

## Scope and evidence

The matrix contains 2,559 graph entries, with 2,275 SDK source-review records and 284 graph-origin review records for synthesized framework members. Each record remains independently unreviewed. The graph-origin work checks identities and emitted inherited comments, not Swift standard-library implementation, and 46 have no emitted graph comments. An audit of the existing four-module static archive located 137 of the 284 members: all 137 render an “Inherited from …” placeholder rather than a full inherited summary. The remaining 147 are outside that proof archive and have not had their destination rendering checked. No API is silently exempted.

Current classifications: 5 documented, 777 partial, 1,769 missing, 8 contradictory. A review record is not a claim that existing API documentation is complete. These counts apply to the pinned arm64 macOS graph, not unobserved platforms or a frozen release API. The matrix status remains `PARTIAL_SEMANTIC_REVIEW` because independent review and inherited destination review are not complete.

The 155 generated frozen-schema definitions were checked against individual schema entries and applicable overlay behavior, and their four associated generated symbol identities were checked against source, graph and the hash-verified schema. The separate mapping audit does not certify schema correctness, qualification, or conformance. Remaining findings and conditional HTTP shutdown status are in `SEMANTIC-REVIEW-CONTINUATION.md`.

## Local verification

- `PYTHONDONTWRITEBYTECODE=1 python3 Docs/Documentation/test_coverage.py -q`: PASS, 14 tests, exit 0.
- Regenerated the matrix using the command in `D00-D01-CHECKPOINT.md` with `--reviews Docs/Documentation/semantic-reviews.json` and the saved inherited graphs, then compared with `cmp`: PASS, identical bytes, exit 0.
- `python3 Docs/Documentation/summarize_coverage.py <regenerated-matrix>` and `cmp` against `coverage-summary.json`: PASS, identical bytes, exit 0.
- `python3 Docs/Documentation/generated-mapping-audit.py --root . --matrix Docs/Documentation/coverage.json` and `cmp` against `generated-mapping-audit.json`: PASS, identical bytes, exit 0; 155 definitions and 620 symbol mappings.
- `python3 Docs/Documentation/inherited-render-audit.py --archive /private/tmp/swift-mcp-sprint2-work/docc-web/static.doccarchive --matrix Docs/Documentation/coverage.json` and `cmp`: PASS, identical bytes, exit 0. All 137 selected render files matched the saved static archive manifest. This is inspection of the original static archive, not a new build.
- In a separate temporary fixture, altered schema bytes and an individual shape-to-definition mapping. Both were rejected by the mapping checker with exit 1. Negative-test stderr is retained locally at `/private/tmp/swift-mcp-mapping-negative-whint7_4/`; it is not native SDK evidence.
- `git diff --stat -- Package.swift Package.resolved Sources Tests`: no tracked changes. Manifest SHA-256 `26c6d6cf75f2341955d3db8a20dc58f8345ab8e6910d058c0d434b196d166f27`; lock SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
- `xcrun docc merge --help` and `xcrun docc process-archive transform-for-static-hosting --help` were inspected read-only on the local host. They exposed landing-page and hosting-path options but no direct-entry global-navigator option. The native four-archive proof and Studio compiler identity remain as recorded in `D00-D01-CHECKPOINT.md`; they were not rebuilt in this continuation.

Local review host: Apple Swift 6.4.2 (`swiftlang-6.4.2.1.9`), Xcode 27.2 (`27B48`), macOS 27.3 (`26C5035r`), arm64. Local DocC binary SHA-256 `c0e136d7bcbb8e4631538b96564e9dfc569c23750227fd34619fd469f5a4dbce`. The local `docc --version` attempt returned an unknown-option diagnostic; this is not a compiler-version claim. The Studio used for the earlier native proof has its own recorded build and binary hash; these hosts are not interchangeable evidence.

## Artifact identities

| Path | Bytes | SHA-256 |
| --- | ---: | --- |
| `semantic-reviews.json` | 1,427,238 | `23c4e5702584946704353dde0940417ea367acd1fdb67d91dd287ef3944bd7f4` |
| `coverage.json` | 8,204,794 | `6dd9d43c09f1dd22a281e5ee5ed2660f1654788c4df934e8c4ce42f061c32897` |
| `coverage-summary.json` | 10,229 | `2a096ffb7fa833b35d70fdd5c2dd65cc881ecedb039baaa020b5d3a16ddc689d` |
| `generated-mapping-audit.py` | 4,001 | `a107bd6d4192b5a7958c669d252ec59963c622c920044e6952a5e24033471f77` |
| `generated-mapping-audit.json` | 352,431 | `91018d1dbc940bfe2c8d300efbce43ab23a31583147c1e14b3cb0332d8fce7f6` |
| `inherited-render-audit.py` | 2,175 | `216e3af496dfbe6e49171a6a2c630e7586434e403de70b1a731a21c7ae7bbc2a` |
| `inherited-render-audit.json` | 80,563 | `1a1a72d9faafbe5112a15afd4821ccf7e6f0b32ec4de51edcffc049ad035eff7` |

Earlier native and synthetic attempts, archive manifests, command exits and private artifact hashes are retained in `D00-D01-CHECKPOINT.md`. The local renderer mutation described in `NAVIGATION-INVESTIGATION.md` was diagnostic only, leaves search scope text inconsistent and is not an approved remedy. Independent review, public-content/source-link policy and a supported navigation disposition are still required before Sprint 2 acceptance or D02.

## Observed qualification drift

Read-only local branch inspection observed `work/rc1-first-integrated-sdk` at `cc26c7edc7eb9518acdbac944bc3b43db376181c`, tree `ceb8a3c740adff5366a70fabfb049cd44878c5d0`; the pinned documentation commit is its ancestor. The diff reports 23 paths, including changes to `Sources/MCPHTTP/HTTPTransport.swift` and `HTTPEventLoopOwner.swift`, HTTP and lifecycle tests, and qualification/dependency evidence. These are local ref observations, not a fetch or admission decision. Reconcile documentation and rerun affected graph/DocC evidence on an approved base after integration admission; do not silently transfer this pinned review to the advanced tree.
