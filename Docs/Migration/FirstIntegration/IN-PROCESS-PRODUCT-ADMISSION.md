# In-process development product admission

The maintainer explicitly approved the corrected candidate `d73cd626294dd75467debed874a6641ae783d07f` in the implementation chat on 2026-12-06. Product admission is limited to development; it does not freeze the API or admit platforms, dependencies, conformance, main or release.

The manifest and registry change is commit `26f7e53c0476be8103b5f90bc6cad62d437f67b7`, tree `a21e613b33c15875971e02f1357e48100c49e1f1`. The external consumer's exact-content assertion is commit `54306635aa5f3a069a5d2e897f1c4c2039cdd5e9`, tree `dc376b4825777b72529e97c7c96536f9d05d11f2`. The latter changes only that example source relative to the product declaration; production source, tests and root graph are unchanged. The product depends on the existing MCPClient, MCPServer and MCPProtocol targets. It does not depend on a testing transport.

On arm64 macOS 27.3 / Apple Swift 6.4.2, with two jobs and free-space monitoring:

| Check | Result and scope |
|---|---|
| Root Debug and Release `swift build --disable-automatic-resolution --jobs 2` | PASS; Release used `26f7e53`, Debug used `5430663`, which has the identical root source and graph |
| Public local-path external consumer, Debug and Release `swift run --package-path Examples/InProcessClient --disable-automatic-resolution --jobs 2 ...` | PASS at `5430663`; actual Core server and Client exchange, exact returned text and session close; no `@testable` or testing transport |
| Release consumer executable | SHA-256 `f4eeacf78cbf28ec88ce539184dfaef6eb798de73d99e0a7129eff8a923a9d65`; Mach-O minimum macOS 15.0, executed on macOS 27.3 |
| Session, Core event/ownership, actual STDIO subprocess tests | PASS at `5430663`: 22 session, 20 Core and 2 STDIO tests |
| Evaluated manifest and conservation | PASS: 20 public products, 22 source targets, 21 test targets, 579 origin records and 446 source/test/reference records; scaffold metadata passes. Synthetic missing-inherited-product, wrong in-process target and unapproved-product cases were rejected. |
| Dependency graph | Root and consumer locks are byte-identical with 27 pins, SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`; all 27 consumer checkouts matched their locked revisions with no tracked changes. |
| iOS 18 simulator target | The public consumer compiled and linked on `5430663`; native SwiftPM emitted an incompatible macOS-sysroot warning. Relinking the same objects with the iPhoneSimulator 27.2 `SDKROOT` succeeded with empty output. The resulting Mach-O declares iOS Simulator 18.0, SHA-256 `620513ae0a5726ad10840c0f650171ec420b5dde1400734b144f70698994f3d2`. No iOS runtime was executed. |

The earlier two STDIO tests failed during setup because `MCP_STDIO_FIXTURE` was unset. That result is retained. The successful rerun used a private temporary fixture package with a byte-identical copy of `Tools/StdioFixture/Sources/StdioFixture/main.swift` (SHA-256 `7f22c3ee138470bc50d858add23433cdd2f4d709cb72e718e5fccb9021f9f048`); its manifest differed only in the SDK path and its lock was a copy of the root's 27 pins. All fixture checkouts matched the lock. The built fixture SHA-256 was `f402adce2b93199e920f63b1955af967c8d0c1b883c93e94fc7a5dd1b0508d66`. The repository fixture's separate 13-pin lock was not changed; it had differed on two shared pins.

The original ownership RED, GREEN and 20-test predecessor evidence remain in [the correction receipt](IN-PROCESS-OWNERSHIP-CORRECTIONS.md). A local-path consumer is not a versioned external consumer. Physical writer suspension, full frozen conformance, actual macOS 15 runtime, iOS 18 device runtime, Linux ARM64/x86_64, dependency/security/license admission, API freeze, exact-tree review and release remain open.

The first iOS diagnostic set `SDKROOT` for the whole SwiftPM process and failed because the host manifest then tried to compile against the simulator SDK. That failure, the subsequent link warning, and the clean separate relink are all retained. The native SwiftPM build system also emitted its deprecation warning. The locally retained log bundle `inprocess-product-admission-20261206.tar.gz` has SHA-256 `90cc6262130ae642783f04ad54126de3530e47bb53ca0e502e04ab0f255c76c4`.
