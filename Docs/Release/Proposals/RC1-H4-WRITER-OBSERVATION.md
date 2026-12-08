# H4 physical writer observation — first HTTP increment

Status PREPARED_NOT_RUN / REVIEW_REQUIRED. Base cd5ee57592d39f86972c7037f5c443206e9f256b, no manifest,
lock, frozen protocol, public initializer or product change. Distinct from
prior scoped shutdown acceptance; S08-T01/T03 under Wave 1 #23.

Reuse the existing actual stalled-receiver SSE witness and accepted-child
tracker. The internal-only optional observation spans the exact
Hummingbird ResponseBodyWriter.write(ByteBuffer) call for each body frame,
not mailbox beginWrite, heartbeat, or transport finish. Public construction
uses nil. The pinned Hummingbird RootResponseBodyWriter delegates directly
to NIOAsyncChannelOutboundWriter.write(.body(buffer)). Record UUID,
byte count, monotonic entry and returned/threw, attach the same actual
Channel through the responder. No artificial gating or deadline increase.

DEBUG test installs an inbound observer in the real accepted child
pipeline via existing afterInsert; callback checks event-loop context,
passes writability events through, and marks observation failure rather
than manufacturing evidence. Bounded collector requires same accepted
channel, actual non-writable transition, one pending body-write ID, two
samples at least 20ms apart in the same non-writable epoch while the
socket peer deliberately does not read. No payload captured. Observe
existing timeout, provider cancellation, complete zero ownership and
later healthy request on same listener; require a returned write on the
reading-control channel and no pending write. Empty observer negative
control cannot produce a witness. Existing uninstrumented tests unchanged.
No changed transport bounds, public API, forced socket writability, or
weakened cleanup. Call-boundary overlap is stronger than mailbox-only
timing, but not an internal NIO continuation or kernel-write trace;
review exact native results and distinguish those claims. A failure to
observe the interval is HOLD, not proof of suspension. The 20ms minimum
is a diagnostic observation criterion, not a production latency promise.

Run native Debug `nativeHTTPH4CorrelatesNonWritableChannelAndPendingBodyWrite`
and original `nativeHTTPStalledWriterClosesAndReleasesTerminalOwnership`
and `nativeHTTPStalledWriterCancelsLiveProviderAndRecovers` on approved
macOS and Linux x86_64/ARM64 POSIX lanes. Original uninstrumented tests
also in Release; DEBUG-only hook does not prove Release H4 or NIOTS/device
closure. Need independently review actual channel/setup, observation,
timing, joined cleanup and named outputs. Historical SD-F03 residual
remains. STDIO physical pipe suspension is independent; do not infer
it from HTTP. No native compile/test, admission or heavy job started.
