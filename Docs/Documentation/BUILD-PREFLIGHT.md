# Sprint 2 native build preflight — PREPARED_NOT_RUN

Baseline documentation worktree HEAD `bc6c466071b39dcaac882942649c2581d29aacba`, tree `e7b829c11512b7090e9e4f0be3cb0b51e3f3949b`. The operator authorized the Mac Studio immediately. The Studio had unrelated Xcode/Swift test and compilation processes active; a separate question is pending on whether to overlap those jobs. Do not start a build until the answer permits it or the other jobs finish.

The Studio is arm64 macOS 27.3 (26C5056a), Xcode 27.2 (27B52), Swift 6.4.2; its DocC binary SHA-256 is `9159abbed3d74f40a12500c02ff7bf856bbf81fb952d86a956f56c9799facd80`. Available storage was observed at 21–29 GiB and is not reserved. The unrelated existing MacBook qualification checkout's `.build` occupied about 3.5 GiB; this does not establish a Studio scratch-size limit. Tentative capacity planning: 8 GiB for independent source/dependency/build/doc output, plus 8 GiB retained free, checked again at launch and monitored during the run. Stop safely before the reserve is exhausted; do not clean unrelated artifacts or alter the guard to obtain success.

A tracked-source-only `git archive` of the exact baseline was transferred to a newly created private Studio directory `/private/tmp/swift-mcp-docc-s2.Y3i7zGX1`. Archive size 7,925,760 bytes; SHA-256 `e13f854be67b7e5b6fce8c4b0c99196ca6de556df456bea005482220ccbc4ed2` on both hosts. All 688 Git blob IDs, including two example symlinks, matched the baseline after extraction. The snapshot is build input, not a second Git worktree or authorization to edit production source. Manifest SHA-256 `26c6d6cf75f2341955d3db8a20dc58f8345ab8e6910d058c0d434b196d166f27`; lock SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`. Reverify after execution and compare every dependency checkout with its locked revision and tracked status.

A read-only check found all 27 locked commit objects in the Studio SwiftPM repository cache. Their presence does not establish a resolved or qualified graph. All lock locations use HTTPS GitHub. Create an isolated cache/scratch and use the exact locked revisions; do not mutate a shared cache, run network resolution, alter root locks or use qualification build artifacts. Confirm the installed commands' behavior with no outbound network. On any missing cache object, graph mismatch, attempted network access, lock drift, nonzero exit or disk-guard failure, stop and retain the evidence; do not silently re-resolve or delete outputs.

Candidate extraction, still **NOT_RUN**, subject to verifying inherited option placement and actual offline cache behavior:

```sh
swift package --package-path "$STAGED_SOURCE" --scratch-path "$ISOLATED_SCRATCH" \
  --cache-path "$ISOLATED_CACHE" --disable-automatic-resolution --skip-update \
  --disable-prefetching --jobs 2 dump-symbol-graph \
  --minimum-access-level public --skip-inherited-docs --emit-extension-block-symbols
```

This is a candidate invocation, not an asserted successful command or admission. `swift package dump-symbol-graph --help` confirms the four graph options, while the parent help identifies scratch/cache and graph-lock flags. Record all actual invocations, their stdout/stderr and status; do not use source links to a private repository as public links. Generate the 20-product graph coverage first. For D01 compile MCPProtocol first with experimental external link support, then MCPServer and MCPClient with that archive as a dependency, and MCPStdio with the necessary dependency archives. Confirm actual symbols and dependency support from the real graphs and compiler diagnostics. The exact catalog inputs, real cross-module links, archive IDs, diagnostics and merge/hosting commands remain NOT_RUN.

The Sprint 1 synthetic article-only warning and corrected attempt remain in their original local temporary directories. They are not real SDK evidence.

## Native run update

The operator authorized overlap with unrelated Studio jobs. The subsequent real graph extraction and DocC attempts, including failures, are recorded in [D00-D01-CHECKPOINT.md](D00-D01-CHECKPOINT.md); the preliminary NOT_RUN status above is historical.
