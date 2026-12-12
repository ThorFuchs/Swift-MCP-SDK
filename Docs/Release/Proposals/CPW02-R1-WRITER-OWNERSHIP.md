# CPW02-R1 — HTTP writer task ownership

**SOURCE_CANDIDATE / ISOLATED_COMPILER_RED_GREEN / NATIVE_NOT_RUN / SECURITY_HOLD / RC1_HOLD.** IC03 / P05, #22 and #23. Base 56485dd5b04d09ac57a7333fbdacea41676a622a, tree 95bfbc457e9cd1ae351d5682c5fbaf334d18e94e. One production file changed; no public API, package, dependency, timeout or test-expectation changes.

## Native RED (operator return)

Run 001, Ubuntu 24.04.5 x86_64, Swift 6.4.2, exact source above. Root locked resolve and graph audit passed (27 checkouts); root-debug-build-tests exit 1 / completed / JOINED. Receipt SHA-256 7703c6824de2e360c0477bb212edbb41bd38f985ada8c2453a8fa74156471fdb. Minimum sampled free 25987624960 bytes; no disk guard. HTTPTransport.swift:525:76 "sending 'writer' risks causing data races". Other SwiftCompile batch jobs and libMCPProtocol.a Libtool reported failure; whether the latter is collateral must be verified, not assumed. No test execution. Preserve the original detached worktree, launcher, evidence, receipts and logs; reported hashes are operator-return identities, not an off-host raw log verification.

## Owner-local repair

Hummingbird 2.29.0 exact aa61ccf3fe6e6c012823a0c08a45d79855a26ee0: ResponseBodyWriter protocol has no Sendable constraint (blob f70579423ab3c49ae3a061daab8dda5da7f41a93); ResponseWriter.writeHead consumes the sender and returns some ResponseBodyWriter (blob b6ca5a97b53b8df163ed25b91c516758262a569d). Concrete RootResponseBodyWriter is internally Sendable but that property is not guaranteed by the opaque public protocol boundary. Remove the new child transfer, not the compiler restriction. The request directly awaits the body writer, and producer plus cancellation/physical-close monitor remain structured children. Retain waitForCompletion after writer return to preserve failure observation if finish raced with fail(). Mailbox monitor closes the channel on expiry/cancellation/failIfPending; its existing deadline and physical-close election are untouched. No unchecked Sendable, unsafe isolation, changed timeout, detached task, suppressed error, or second terminal response. Direct await must still return; physical closure and join behavior require native runtime evidence.

## Executed independent compiler model (not SDK)

Debian 13, Linux x86_64, Swift 6.2.1, Swift language mode 6. Two distinct modules model the publicly opaque return with a Sendable concrete writer and a consuming move-only sender. Same-module model with Sendable concrete type did not reproduce RED; actual cross-module variant did. Exact tested source blobs Upstream.swift 8797cccf02b7c71ae6176aaee3fcdccd36d477a8 and Client.swift 3ae2aa08cbb232830a042464f048a2cdf604444b. In a disposable directory containing the two files, executed:

```bash
swiftc -swift-version 6 -parse-as-library -emit-module -emit-library -module-name Upstream Upstream.swift -o libUpstream.so
swiftc -swift-version 6 -parse-as-library -D RED -I . -L . -lUpstream Client.swift -o cross-red
# expected exit 1; sending 'writer' risks causing data races
swiftc -swift-version 6 -parse-as-library -I . -L . -lUpstream Client.swift -o cross-green
LD_LIBRARY_PATH=. ./cross-green
swiftc -swift-version 6 -parse-as-library -O -I . -L . -lUpstream Client.swift -o cross-green-o
LD_LIBRARY_PATH=. ./cross-green-o
```

Actual cross-module RED exit 1, compiler log SHA-256 7d713d2752df60622a4f4f09dea227a7dfadf166b66824108201d41dfa568901. Both GREEN executions exit 0 with WRITER_OWNERSHIP_GREEN writes=1 finishes=1. This is a reduced compiler and single-write/finish ownership witness, not Hummingbird or NIO integration, actual deadline/backpressure/cancellation/runtime proof, or a full Swift 6.4.2 build.

## Next qualification

New detached source and fresh external scratch/evidence; all six final lockfiles, all six manifests, helpers, 16 GiB entry/4 GiB live guard unchanged. Rerun CPW02 exact 24-function focus including head/static observations, deadline and body stall/physical channel closure witnesses, plus the 29 real STDIO functions. Actual head/static suspension, full Debug/Release, conformance, external consumers/platform and security remain open. No old source mutation or warm build cache reuse. Stop and retain actual new compiler/link/runtime RED; do not infer Libtool recovery.
