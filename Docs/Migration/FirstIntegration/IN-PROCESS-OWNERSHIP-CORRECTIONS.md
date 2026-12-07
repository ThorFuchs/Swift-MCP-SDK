# In-process ownership correction evidence

**Status: corrected source received narrow maintainer admission as a development product on 2026-12-06; API freeze and release admission remain open.** The independent [review](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/20#pullrequestreview-6213424395) identified IPC-F01 and IPC-F02 at commit `6dafb3e996e6fcc31ae334deca69148e69a1136f`, tree `ae9b3ea0c75b1863946e3613a8c4c070058a3572`.

Test-first commit `baca9fa7b8e3f6f73e70a2274ae9cefd54951f66`, tree `d4dea7654fff290491308317e355df05e877a4bf`, adds internal synchronization and the two witnesses while retaining the faulty admission logic. Source correction commit `0f133499b3f05a4f3a3d815449428aff9517b750`, tree `2760cd3cb71e3beff881abafef00f9e94cfddc82`, contains both fixes. The existing public signatures, limits, UUID origin and canonical Core delivery are unchanged.

* IPC-F01: all registered owners remain charged against total capacity, and all registered non-active owners against queued capacity, through inspection and cleanup. The eligible FIFO still skips canceled operations. The witness holds a canceled queued inspection, finishes the active exchange, verifies the lingering non-active owner and its retained charge, fills active capacity, observes saturation, releases the inspection, and verifies recovery and zero owned counters.
* IPC-F02: one tracked finish operation is allowed. A concurrent call immediately returns `Failure.saturated`. Close joins an accepted finish before origin-specific cleanup and clears its ownership. The witness holds the control, observes saturation and close waiting, then proves a different session's subscription still receives events. The existing suite also covers a canceled close waiter and an uncooperative provider; no fixed completion time for uncooperative host code is claimed.

On macOS 27.3 (26C5035r), Apple Swift 6.4.2, arm64, using the existing resolved development graph and `--jobs 2`:

| Check | Result | Exact subject |
|---|---|---|
| Focused witnesses, before fix | **RED**, 2 tests / 2 expected failures: extra queued admission and missing finish saturation | `baca9fa7b8e3f6f73e70a2274ae9cefd54951f66` |
| Focused witnesses, after fix | **GREEN**, 2 tests | `0f133499b3f05a4f3a3d815449428aff9517b750` |
| Complete session suite | **GREEN**, 22 tests, including the 20 pre-existing cases | `0f133499b3f05a4f3a3d815449428aff9517b750` |
| Core `InProcessDeliveryTests`, `RestorationEventCases`, `RestorationEventOwnershipCases`, `S07TerminalOwnership` | **GREEN**, 20 tests | `0f133499b3f05a4f3a3d815449428aff9517b750` |
| Source-conservation checker, evaluated manifest | PASS, 579 records and 446 source/test/reference records; 19 public products, 22 source targets, 21 test targets | `0f133499b3f05a4f3a3d815449428aff9517b750` |
| Integrated root `swift build --disable-automatic-resolution --jobs 2` | **GREEN**, Debug | `f12b285e5f57be3dad69f44f26c0f2ce2ad53705` |

Focused command: `swift test --disable-automatic-resolution --jobs 2 --filter 'cancelledQueuedInspectionRemainsChargedUntilCleanup|concurrentFinishSaturatesAndCloseJoinsOwnedControl'`. Full command: `swift test --skip-build --disable-automatic-resolution --jobs 2 --filter 'SessionIntegrationTests|InProcessDeliveryTests|RestorationEventCases|RestorationEventOwnershipCases|S07TerminalOwnership'`. The test-first run used `--skip-build` after building the uncorrected tests. Full test logs and conservation output are retained locally in `ipc-ownership-corrections-20261206.tar.gz` (SHA-256 `009a9f39cb02f1b99d63513b0270575e34a295fc5f39d9ac908c3ba699381510`), separately from the prior 20-test evidence. Root `Package.resolved` remains 27 pins, SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.

The [external consumer](../../../Examples/InProcessClient/README.md) uses the admitted library; its current build and run evidence is in the [product admission receipt](IN-PROCESS-PRODUCT-ADMISSION.md). Full current-tree Release, minimum macOS runtime, iOS device runtime, Linux, physical writer suspension, full conformance, dependency admission and release admission remain open. No result here admits those gates.
