# LNX01 — streaming curl stop-phase investigation

Status: `ROOT_CAUSE_WITNESSED_X86_64 / TEST_HARNESS_CORRECTION_AND_TARGETED_REGRESSION_ACCEPTED_SCOPED`.
No production source, dependency, protocol or release admission change.

## Original x86_64 runtime witness

Operator-provided run 001 evidence: exact SDK
`b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e`, tree
`e0ec1ceaaa35c5d5c51924c62be00524aa19844e`, 27-pin lock SHA-256
`2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Ubuntu 24.04.5 / x86_64 / Swift 6.4.2. Both 27-checkout audits matched.
Build completed in 455.31 s. The single selected test
`nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals` ran for
56.207 s, failed with one issue, and command exited 1 after 516.157 s.
The disk guard did not trigger (minimum sampled free 23,145,009,152 bytes).

Exact stop marker:
```
HTTPS_STREAM_STOP waitFailed elapsed=15.000675406000001 seconds childRunning=true stdoutEOF=false subscriptions=2 requests=2 connections=2 error=deadline
```
The reported stdout SHA-256 is
`15735925e457b7e1ac6c9746d98c36be38ae5f52eec2dc69d39ff9089bc7e97f`;
stderr SHA-256
`dcd047862a527ab04527219cc8f5ef334303f74eaf26ca05c108fd28ffd5a1da`.
These are operator-reported receipts; no independent raw-log rehash here.
The later cancellation diagnostic is retained, not a cause attribution.

## Independent x86_64 reproduction (run 002)

Operator-provided final receipt for the same SDK commit/tree/lock, using
the consolidated launcher at `9c9f1b4f21b8e23306dbca8d5fb002e42d5be849`.
Both graph/workspace/lock/clean-checkout audits matched all 27 pins.
Test command exited 1 after 530.136576017 s; reason completed, cleanup
JOINED, error_type null, minimum sampled free 18,928,369,664 bytes.
No named test pass observed. Overall HOLD.

```
HTTPS_STREAM_STOP waitFailed elapsed=15.000279990000001 seconds childRunning=true stdoutEOF=false subscriptions=2 requests=2 connections=2 error=deadline
```

Reported stdout SHA-256:
`349efe735963368c91838bd3d3364c44d697269768dee11b86b099b9c382b1b4`.
Reported stderr SHA-256:
`69e5b931865fec6a34fddc92f6982be8fa86155defeaf0d291f7a4026f1d2633`.
This reproduces the same exact stop-phase state across two separately
built runs. It is not yet a root-cause attribution. The supervisor joined
owned descendants after the command; that does not prove the test's own
child termination occurred within its 15-second wait.

The next exact SDK discriminator remains the test-only commit
`c86ac4fca2fd2484921b38fad56781cd08ca280b`, tree
`9ce5bc50d4c5f22a3875fd4cab210c3e8ef39cfa`.
Its package and production inputs are unchanged from the runtime RED.
The isolated signal probe should run first. Reuse the completed run 002
scratch/cache at the same source path, with no simultaneous writer and
with exact prior and new audits. Keep original top-level receipts intact
and put new logs in a fresh run directory. Reused build intermediates
are mutable working data, not an immutable historical archive. The new
warm runner is a prepared execution adapter, not executed qualification.

## Source-supported mechanism

The exact test helper launches curl with Foundation Process and invokes
`terminate()` before waiting for both child/EOF and subscription cleanup.
The Swift 6.4.2 corelibs Foundation release-tag Process.swift (blob
`d00ace1baae774104ff1b29a874dce4f52871008`) sends SIGTERM with kill; this
launch path does not set POSIX_SPAWN_SETSIGMASK or POSIX_SPAWN_SETSIGDEF.
The Swift 6.4.2 libdispatch release-tag init.c (blob
`b7364fea3d11b26bd776d6b996f649b3f1630638`) and queue.c (blob
`0f5c9199b4838610650777d003adec5846e90c5f`) show a worker-thread mask
that can block SIGTERM. A blocked mask is inherited through exec unless
explicitly changed. This does not yet prove the actual failed curl's mask.

## Standalone control

The adjacent Swift probe compiled and ran on the analysis environment,
Debian 13 x86_64 / Swift 6.2.1 / GNU coreutils 9.7. Source Git blob
`c6fbb760fc83b70a7dd509d76945465a3e8de23f`.
With explicit inherited SIGTERM block, the finite sleep child had
SigBlk 0x4000, remained running after terminate(), and ShdPnd became
0x4000. It later exited normally. With GNU env --default-signal=TERM,
the child had an unblocked/default SIGTERM, exited by signal 15, and
joined. Result: PASS_SIGNAL_MASK_MECHANISM_ONLY; no SDK or 6.4.2
runtime qualification follows. Repeat this small probe on the actual
Codespace before inferring mechanism transfer.

## Exact-candidate discriminator

The test-only diagnostic adds a read-only launch-thread mask query and
bounded selected /proc status observations for the owned curl immediately
before/after stop and on the existing wait failure. It does not emit
arguments, headers, tokens or environment. Existing 15-second wait,
curl maximum lifetime, assertions, parser and stop behavior are unchanged.
If the owned curl has SIGTERM blocked and pending on the failed stop,
that supports the inherited-mask attribution for the witnessed case.

A prospective correction is limited to the Linux test helper's launch:
GNU env --default-signal=TERM execs the exact curl command and resets
only that child's SIGTERM handling. It does not change host signal
dispositions or production code, increase deadlines, or force-kill curl
to turn a failed stop into success. Verify actual curl identity, mask,
exit/EOF, the first subscription removal, the surviving second principal's
failure event and normal shutdown with all original assertions intact.

Do not reclassify the other three Linux test cases or the prior macOS
shutdown residual on the basis of this harness finding.

## Run 003 — actual mechanism and SDK discriminator

Operator return for SDK `c86ac4fca2fd2484921b38fad56781cd08ca280b`, tree
`9ce5bc50d4c5f22a3875fd4cab210c3e8ef39cfa`, Swift 6.4.2 on the x86_64
Ubuntu 24.04.5 Codespace, reusing run 002 scratch. The isolated probe exited
0 with PASS_SIGNAL_MASK_MECHANISM_ONLY. The blocked sleep control had
SigBlk=0x4000, remained running after 0.505671291 s, and ShdPnd=0x4000;
it subsequently joined with normal exit 0. The reset control had SigBlk=0,
joined in 0.010227354 s with uncaught signal 15.

The actual SDK diagnostic exited 1 / HOLD, with both full 27-pin audits
matching and prior receipts unchanged. Both launch threads had SIGTERM
blocked (mask query success). The owned, single-threaded curl for the first
principal had SigBlk=fffffffe3bfbea27 (SIGTERM bit set), SigCgt=0 and no
pending SIGTERM before stop. ShdPnd became 0x4000 after terminate() and
remained 0x4000 at the 15.001828452 s deadline. The child was still sleeping,
Foundation reported running, stdout EOF had not occurred, and subscriptions,
requests and connections each remained at two. This witnesses the immediate
cause of the stop failure in the test harness, not a proof of server health.
Raw run-003 log digests are not supplied in the operator return; retain and
verify the original receipts during the next controlled replay.

## Minimal correction candidate

Only the Linux HTTPStreamingCurl test helper's launch is changed: GNU
`/usr/bin/env --default-signal=TERM /usr/bin/curl` execs the same curl command
with SIGTERM defaulted and unblocked in the child. macOS launch is unchanged.
The original stop operation, wait predicates, timeouts, certificate checks,
principal isolation, SSE assertions, second-principal event and shutdown
assertions remain unchanged. The Linux stop test now also requires uncaught
SIGTERM (15), rather than accepting a natural curl timeout as a stop witness.
Existing diagnostic markers remain; the new HTTPS_STREAM_EXIT marker records
the actual termination reason and status. No production code, manifest,
lock or protocol authority changes. Full test GREEN is NOT_RUN at authoring.
The other Linux lifecycle findings and any broader closure remain open.

## Run 004 — exact test-harness correction GREEN

Operator-provided terminal return for correction commit `a64f5a093b7cb71b02c1566f5047bb0590121e5e`, tree
`9222669eb60887d72afa12275835325902b6e567`, with launcher commit
`6f151e941c2f4eafdcbc1f9f3a867bb8bbdc515c`. Ubuntu 24.04.5 / x86_64 / Swift 6.4.2 / curl 8.5.0;
Debug, two build jobs, serial filtered test, run 002 scratch/cache reused.
The 27-pin lock remained unchanged and both graph/workspace/lock/clean
checkout audits matched. The predecessor top-level receipts were rechecked
unchanged. All four stages (checkout, graph-before, diagnostic, graph-after)
exited 0, reason completed, cleanup JOINED. Network isolation was not enabled.

The parent launch-thread SIGTERM mask was still blocked for both clients.
The actual first curl child mask changed from RED 0xfffffffe3bfbea27 to
GREEN 0xfffffffe3bfbaa27, XOR exactly 0x4000. The child's SIGTERM was
unblocked and not ignored. The stop sent SIGTERM, observed exit reason 1 /
status 15, and joined within 0.002834226 s with stdout EOF, subscriptions=1,
requests=1, connections=1. The entire original selected test, including the
remaining principal's failure event and ordered graceful shutdown assertions,
passed in 40.059 s (one test, one suite, 40.060 s). No deadline or production
source was changed. The actual swift test command took 81.018413515 s,
minimum sampled free 18,907,488,256 bytes, exit 0 / completed / JOINED.

Reported diagnostic stdout SHA-256:
`e468b9eaffdcd75a30b740c2fb53054f0fe88cb56e3cad2926ae31f5f59db359`.
Reported diagnostic stderr SHA-256:
`f4f9d09c9399b616034abdea73653a2fa2b751a176ffacf7e97b735d91fe355a`.
Reported summary: PASS_SCOPED_PENDING_REVIEW, signal_reset_observed=true,
sigterm_exit_observed=true, stop_joined_observed=true,
named_test_pass_observed=true, prior_receipts_unchanged=true.

Control Tower review recommendation: ACCEPT_SCOPED for this exact x86_64
Debug test-harness correction and witnessed runtime test. This is a
source-reviewed, operator-reported RED/GREEN pair; raw logs remain in the
operator workspace, not independently rehashed by the Control Tower.
The measured stop interval is not a production performance benchmark.
No merge, maintainer admission, ARM64 replay, Release run, general transport
closure, dependency/security admission or RC1 release follows automatically.
The remaining historical Linux cases require separate actual execution:
plain HTTP task notifications, D02 complete-then-close, and parameterized
bound readiness/shutdown (HTTP and TLS). The overlapping HTTPS lifecycle
case also uses the changed helper. Preserve the peer-process-exit test as a
separate signal-sensitive control; its different curl launch path is unchanged.

## Run 005 — all five test commands exit zero, one classification HOLD

Operator return on the unchanged exact GREEN SDK a64f5a09 / tree
9222669e, x86_64 Ubuntu 24.04.5 / Swift 6.4.2 Debug. Both 27-pin audits
matched and all predecessor receipts were reported unchanged. All five
test commands exited zero, completed, cleanup JOINED. Plain HTTP task
notifications, D02 complete-then-close, overlapping HTTPS lifecycle,
and TLS peer-process exit each have named PASS. Bound readiness/shutdown
has both parameter join receipts, but the original classifier reported
neither named PASS nor named FAIL, therefore the original run is HOLD.
There is no new runtime RED in this return. The original summary and
all raw logs must remain unchanged.

The exact Swift 6.4.2 [human-readable recorder](https://github.com/swiftlang/swift-testing/blob/swift-6.4.2-RELEASE/Sources/Testing/Events/Recorder/Event.HumanReadableOutputRecorder.swift)
and [recorder tests](https://github.com/swiftlang/swift-testing/blob/swift-6.4.2-RELEASE/Tests/TestingTests/EventRecorderTests.swift)
show the aggregate parameterized format inserts "with N test cases"
between the function title and "passed after". Our previous regex did
not allow that text. Actual raw Run 005 output is still required.

The new shared classifier requires the exact named clean PASS, for the
parameterized case exactly two test cases and one join per tls value,
and the single-test clean run aggregate. The read-only reconciler
rehashes all seven stage stdout/stderr pairs, checks command/exit/cleanup
receipts and predecessor inventories, and writes nothing to the original
run. It uses recorded historical dependency-audit dispositions; it is
not another SDK build or live graph audit. Fifteen synthetic controls
passed in the analysis container (twelve log-parser controls, three
receipt controls including log tamper and predecessor drift). No actual
Run 005 log reclassification has yet been executed. Preserve HOLD until
the offline review returns PASS_SCOPED_PENDING_REVIEW.

## Run 005 — offline reconciliation and scoped maintainer admission (2026-12-08)

The operator executed the read-only reconciler extracted from exact commit
`0a6820fc6ff29ea76ffe6f27765a3796ae2a736e`, verified Git blob
`3fd303f6620149b17d8d87992cbef3627da48eb6`, against
`/workspaces/rc1-linux-run-005-regression`. Output:
`PASS_SCOPED_PENDING_REVIEW / OFFLINE_RECEIPT_RECLASSIFICATION_ONLY`.
The original summary remains HOLD, SHA-256
`c4cbd3f7cb7ce2e3f910a93569f5c1469fa5c474e122981815e74b3936ce2fb2`.
Seven stage stdout/stderr digest pairs verified; recorded historical
27-pin audits matched; original and predecessor top-level receipts unchanged.
All five functions have exactly one named PASS and clean run aggregate:

| Function | Named duration (s) | Additional witness |
|---|---:|---|
| nativeHTTPTaskStatusNotificationsUseOwnedListenStreams | 39.567 | named clean pass |
| nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose | 32.907 | named clean pass |
| boundReadinessClosesAcceptedSubscriptionChannelsAndListener(tls:) | 33.206 | 2 cases, one service/client join per false/true |
| tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen | 33.007 | named clean pass |
| nativeTLSPeerProcessExitCancelsBeforeResponseHead | 38.262 | separate, not SIGTERM-specific |

Maintainer accepted the Control Tower recommendation on 2026-12-08:
`ACCEPT_SCOPED` for the witnessed immediate LNX01 cause, test-only
correction and six selected test functions / seven cases across runs
004–005, on exact SDK a64f5a093b7cb71b02c1566f5047bb0590121e5e,
tree 9222669eb60887d72afa12275835325902b6e567, unchanged lock,
Ubuntu 24.04.5 native x86_64 Swift 6.4.2 Debug. Basis: source review,
operator-reported native execution and operator-executed receipt
reconciliation; Control Tower did not retrieve/re-hash private raw
logs independently. No replay or live dependency audit in reconciliation.
Keep runs 001–003 RED/HOLD and original 005 HOLD; no rewriting.
The previous pending statements above are historical checkpoints.

This does not transfer to a changed production candidate, ARM64,
Release, broad Linux/platform, physical writer suspension, dependencies,
security, API freeze or RC1 release. Prior macOS SD-F03 residual remains.
Integration delta review and separate admission precede PR #22 changes.
