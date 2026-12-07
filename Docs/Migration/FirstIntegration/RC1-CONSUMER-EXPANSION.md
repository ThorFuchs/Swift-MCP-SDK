# Wave 1 independent consumer expansion

## STDIO — development host PASS_SCOPED / decision pending

Fixture source `ca000fd2671008f10663a6ccde6346c42c0df0d4`, tree `3f9df6fb7624f4f9c08e79d7d76d801d72dc5249`; SDK dependency is the distinct revision `07317eece78f15de8556014744905e3261329338`, tree `6abe99e6241cba8b55b7adb9b46e36e4e85fc022`. The fixture has public SwiftPM product dependencies and no `@testable`, direct SDK source path, testing transport, new SDK runtime or production source change. It runs on arm64 macOS 27.3 / Apple Swift 6.4.2, not on minimum macOS or Linux.

A fresh external directory was prepared on the authorized T7 and seeded with a copy of the earlier independent build cache, retaining the original. SwiftPM `resolve` actually completed, and `python3 audit-resolution.py` passed before and after the executions: all 27 root versions, revisions and clean checkouts matched, no missing/changed/extra dependencies. Root lock SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`; consumer lock `0adb9ae8bc3a752ac0394319e108274e1f254d5d5ab1abe49d459098de4bfa3a`. Fixture Swift source SHA-256 `d5a61b2d70f06a20a1cfa9ca4960314b23d14c03558418f2c930a28f6b5cbd2b`; raw observer `235b61de99bde231cb4055eee9f2357c4d1e02a691ceeb05b91a7260dc88ff84`.

For each configuration, with actual working directory and complete command, times, exit and disk status in the private receipts:

- `swift build --cache-path /Volumes/SwiftMCP-RC1-Qualification/consumer/stdio-swiftpm-cache --disable-automatic-resolution --jobs 2 -c <debug|release> --product RC1StdioConsumer`: exit 0, actual compilation and link. The copied cache produced stale-path warnings retained in the logs.
- `python3 -B verify-raw-stdio.py .build/out/Products/<Debug|Release>/RC1StdioConsumer --output-dir <new private raw directory>`: exit 0. An independent observer sent one JSON-RPC `tools/list` frame and verified one correctly correlated protocol response on stdout, diagnostics only on stderr, and child exit 0.
- `swift run --cache-path /Volumes/SwiftMCP-RC1-Qualification/consumer/stdio-swiftpm-cache --disable-automatic-resolution --skip-build -c <debug|release> RC1StdioConsumer`: exit 0. A real separate server process and public client exercised discovery, Tools, Resources, Prompts, deterministic out-of-order request/reply correlation, cooperative cancellation and joined shutdown. The observed child exited 0; writer bytes, active, requests, buffered and events were zero.

Debug build 180.534 s and runtime 56.132 s; Release build 171.716 s and runtime 28.1 s. The separate raw observers also passed in both configurations. The operator allowed overlap with identified MacBook work for this wave; it is not a permanent reservation. Two-volume 4-GiB disk guards were active and no foreign process or cache was deleted.

Private archive `wave1-stdio-consumer-ca000fd.tar.gz`, 21,946 bytes, SHA-256 `88e07453d44f22186af4ed19ea01620a1af4a2762ca1fa79e91bd9b3ba5c1445`, contains the exact fixture inputs, lock, raw stdout/stderr, and individual command/exit receipts with member hashes independently rechecked after archive creation. Prior evidence is untouched. This does not admit other STDIO platforms or the final versioned consumer.

## HTTPS and OAuth A1–A5

The public-API fixture is a separate prepared witness. It uses synthetic local identities and an isolated local issuer; it is not an SDK authorization-server implementation. Actual execution results, failures, TLS backend and missing coverage must be recorded before any HTTPS/OAuth admission. The HTTPS fixture does not establish physical writer suspension, a real user credential flow, an iOS device or Linux runtime. A6 remains deferred.

## Remaining hosts

Profile A needs macOS 15 and Ubuntu ARM64/x86_64 actual STDIO/HTTP runs; profile B needs applicable macOS/iOS/iPadOS/Linux HTTPS/OAuth runs; profile C needs independent in-process/loopback trust, cancellation and backpressure on supported platforms; profile D needs real foreground iOS/iPadOS device, local-network authorization where applicable, background transition, shutdown and recovery. The [existing profile ledger](../../Release/PRODUCT-READINESS.md#deployment-profile-gate-ledger) remains authoritative. Version-based admission requires a separately approved release identity. Obtain actual host, storage, signing/network and spending authorization before each applicable native lane.
