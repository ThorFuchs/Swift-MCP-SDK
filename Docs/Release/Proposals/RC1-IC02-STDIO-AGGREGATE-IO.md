# IC02 — aggregate STDIO client I/O ownership

**PREPARED_NOT_RUN / REVIEW_REQUIRED**. S03-T02 and S03-T06. Base IC05 `3fe1a0ae536602bbb46cfabb49cbf6a6f6a2c26e`; test-first `a3c731cfe0803c80bf4bfef81db8a46c042090cb`. No native RED/GREEN claimed.

## Source finding and proposed contract

The existing STDIO client has per-route inbox frame/byte limits and a shared exact-identity reservation budget. Its outgoing AsyncStream had no aggregate admission; incoming queues could independently fill on many routes and did not charge a frame while a callback was suspended. Cancellation enqueued another frame without admission. Neither per-line parsing limits nor bounded identity retention establish aggregate I/O ownership.

Propose two independent inclusive ledgers, each 512 frames / 33,554,432 payload bytes, for one child run and its unwinding callers. The fixed internal policy aligns the byte scale with existing SDK cache limits; it is not an approved public configurable policy or heap/RSS bound. Incoming includes queued and currently delivered frames. Outgoing includes queued/current writes and an unspent cancellation frame reserved atomically with every admitted request, including the newline. Count separately bounds frame overhead. No new public signature or product.

Admission/transfer/release under the existing mutex:
- Before yielding a request reserve its exact wire identities and BOTH outgoing frames/bytes. Refuse atomically with existing busy error; no request/cancel or retired identity is created by a refused admission.
- Release outgoing write charge only when the awaited writer call completes or throws, not when it dequeues. Cancellation transfers the already-reserved frame to the same writer; terminal receipt instead releases the unused reservation. No lossy buffering or second writer.
- Incoming frame reservation precedes inbox yield, retains through the actual receiver callback, and is released on return or route unwind. Existing per-route bounds and terminal/identity semantics remain. Overflow stops only the affected route; if its terminal has already arrived no cancellation is sent.
- On actual joined run teardown discard remaining outgoing charges and clear unspent route reservations. Old receiver ownership continues to count until it unwinds; a new run still cannot overtake it. No automatic replay.
- LineReader rejects the next oversized byte before append. This does not change framing.

## Evidence and limits

Three new tests: inclusive frame/byte arithmetic and atomic refusal; real shell peer cancellation reservation with second request refused before wire, cancellation observed once and subsequent recovery; two suspended real peer receiver callbacks occupy the shared incoming cap, further terminal is refused, release/recovery and no post-terminal cancel. Test-first source commit retained; no native execution or physical stalled-write proof here. Existing STDIO lifecycle/retirement/EOF/child-process tests unchanged. Run focused suite and all previous native STDIO receipts on exact candidate, including Debug/Release and both Linux architectures.

This bounds SDK-admitted payload ownership, not caller-owned Data, transient parse/copy buffers, line arrays returned by the subprocess API, kernel pipes, Swift allocator memory or a physically suspended writer; the latter still requires a native witness. HTTP aggregate I/O, Core logical exchange bounds, effective authority contract, remaining D4 policy, IC03 physical HTTP writes and full qualification remain open. No manifest, lock, frozen reference, CI dispatch, merge or release action.

## Isolated arithmetic check (2026-12-09)

The new StdioFrameBudget.swift was reconstructed in an isolated Linux x86_64 analysis environment and verified using git hash-object against the repository blob a5572ebcad3c231942a84fa2bf5b890115d0c619. Actual compiler: Swift 6.2.1, language mode 6. An independent harness first failed to compile because its top-level test counter was MainActor-isolated; the harness helper alone received @MainActor. The production blob was unchanged. Then swiftc -swift-version 6 and swiftc -swift-version 6 -O each compiled that exact source and the harness, and both executables exited successfully with STANDALONE_LEDGER_CHECKS=16 PASS. Checks covered inclusive capacity, atomic refusal, Int.max inputs, release, joined reset, request/cancel pair reservation and later reuse. This is 32 isolated arithmetic assertions, not a native SDK build, not execution of the three repository test functions, and not a physical writer or child-process witness. The first harness failure remains recorded as a harness failure, not SDK RED. No full native admission follows.
