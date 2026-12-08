# LNX01 — streaming curl stop-phase investigation

Status: `RUNTIME_RED_CONFIRMED_X86_64 / SIGNAL_INHERITANCE_HYPOTHESIS`.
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

Run 002 is not yet reported complete. Its build log and presence of the
diagnostic stdout/stderr show that the stronger pre-run audit returned
successfully and the test command began. Do not start another SDK build until
its final receipt and ownership cleanup are reconciled.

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
