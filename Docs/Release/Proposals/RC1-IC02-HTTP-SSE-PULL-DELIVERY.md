# IC02 — HTTP SSE incremental pull delivery

**PREPARED_NOT_RUN / REVIEW_REQUIRED**. S03-T02 and S03-T03. Base IC02 STDIO `bcc66aac0efaf2b0aa8be84f439a961ad2c66dd9`; test-first `978012e7de81fa47885bc2fc2d8a5b322b5ecbc2`. No native RED/GREEN claimed.

## Finding and source contract

HTTPClientTransport previously copied each NIO response chunk into an Array and had the parser accumulate every complete event in a [Data] array before calling the receiver. A chunk could contain many events, and callback failure could be preceded by parsing unrelated trailing bytes. Move the existing incremental parser to an internal source file and change its production path to consume the ByteBuffer readable view, yield at most one event per byte, await its receiver, then continue. No second grammar, queue, Task or public API. The received upstream chunk remains owned by the active exchange; no bound on AHC/NIO buffers or all concurrent exchanges is inferred.

Check line capacity before appending the next byte. Check aggregate data-line and newline addition before appending either; preserve inclusive maximumMessageBytes semantics, CR/LF handling, comment/ignored fields, split input and the original EOF final-event behavior. Reject nonpositive public message limits at exchange entry rather than forwarding them to the collection API. Check cancellation at delivery entry, every 1024 bytes during parsing and before/after each awaited callback. Receiver failure stops before consuming later bytes. A later size failure no longer suppresses already delivered prefix events in the same chunk (consistent with incremental delivery across separate chunks); the exchange still throws, never reports a successful complete result from an oversized event. Existing synchronous parser assertions are retained verbatim with test-only adapters over the same byte consumer.

Five new regression functions exercise 200 events in one input, callback failure precedence versus a later oversized line, prefix delivery before aggregate size failure, inclusive multiline/EOF with split CRLF, and pre-cancelled delivery. Native SDK/real HTTP executions remain NOT_RUN. The original loopback SSE/JSON, MRTR, authorization and subscription tests remain. This is the per-exchange SSE ownership slice, not closure of aggregate HTTP request admission, retained Client state, challenge retry authority, or IC03 physical server writes.

No manifest, dependency, frozen reference, product or public signature change; no merge, CI dispatch or release action.
