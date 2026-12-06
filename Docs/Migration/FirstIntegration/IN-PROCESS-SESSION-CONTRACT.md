# S07 proposal: production in-process session contract

**Status: NARROW DEVELOPMENT PRODUCT ADMISSION; API freeze and release admission remain pending.** The [independent review](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/20#pullrequestreview-6213073114) assessed the contract at `eaf5540ef8ec7c4a83678d7b522acd7adf9d76a5` and required a narrow final source review before a public product was added. The maintainer approved the corrected candidate in the implementation chat on 2026-12-06. The public development target implements the contract below; its tests and remaining gaps are recorded with the implementation receipt. The earlier [Core seam evidence](DIRECT-EVENT-RESULTS.md) does not by itself qualify the session.

## Candidate public surface

The `MCPInProcess` product depends on the existing `MCPClient`, `MCPServer` and `MCPProtocol` modules, never `MCPServerTesting`, HTTP or STDIO. Admitted development spelling and defaults:

```swift
public actor InProcessSession: ClientTransport {
    public struct Limits: Sendable {
        public init(maximumActiveExchanges: Int = 16,
                    maximumQueuedExchanges: Int = 16,
                    maximumRetainedRequestBytes: Int = 16_777_216) throws
    }
    public enum Failure: Error, Sendable, Equatable {
        case invalidLimits, closed, saturated, nonRequest, reentrantClose, reentrantExchange
    }
    public init(server: Server, principal: VerifiedPrincipal, limits: Limits? = nil) throws
    public nonisolated func exchange(_ request: OutgoingRequest,
                         receive: @escaping @Sendable (Data) async throws -> Void) async throws
    public func finishSubscriptions() async throws
    public func close() async throws
}
```

The development library product implements this surface; its admission does not freeze the API or admit a release. The limits initializer validates active `1...1024`, queued `1...4096`, and retained bytes `1...268_435_456`, using checked arithmetic. `nil` means the shown defaults. These are session limits, not new Core defaults; API freeze remains separately gated. The host supplies the already verified `VerifiedPrincipal`; the session does not authenticate caller metadata or infer identity from the request.

Each session generates a stable origin from a fresh UUID and never accepts a caller-controlled origin. The UUID provides a sufficiently collision-resistant ownership namespace without a process-wide counter or exhaustion state. This is isolation within a trusted process, not a secret or an authorization credential: a host with direct `Server` access must not deliberately reuse the reserved origin namespace. **Use one `Client` per `InProcessSession`.** Each `Client` starts request IDs at 1; overlapping duplicate IDs on a shared session are rejected using Core's inspected correlation, without ID rewriting or cross-delivery.

## Ownership, admission and cancellation

`exchange` checks the open state and admits the call into a bounded per-session active/queue registry **before** any suspending inspection. FIFO applies to eligible accepted waiters; a full queue or logical byte budget returns `saturated` without inspecting or invoking the sink. All outstanding owners remain charged against count admission until their inspection and cleanup finish, including canceled entries already removed from the eligible FIFO. Accepted bodies are limited by the Core server's `messageBytes` and the session's aggregate retained-byte budget, including queued bodies. Before retaining an inspected `AdmittedIngress`, the session charges any additional `retainedBytes` beyond its existing body charge with checked arithmetic; if that reservation fails it discards the ticket and returns `saturated`. The implementation must account for the finite transient inspection result and Core buffers; the logical charge is not a promise about total process memory or caller-owned callback captures.

After every suspension, cancellation and close state are rechecked. The canonical `Server.inspectIngress` uses the session principal and origin with `acceptNotifications: false`, then the package-scoped direct-event seam consumes the returned ticket once. A notification disposition returns `nonRequest` and must have no cancellation-notification side effect. A malformed request that Core admits for an error response retains Core's existing behavior. `OutgoingRequest.body` is the wire authority; routing fields and `id` must not be used to replace the parsed principal, origin, Core request ID, or cancellation target. The transport does not introduce a second parser or protocol engine. The client continues to check response correlation.

The caller's task cancellation cancels and joins only its own accepted or queued exchange. The session owns and bounds every operation it starts; no detached work or unregistered inspect/dispatch task may escape closure. Unclaimed ingress is discarded exactly once on cancellation, saturation, close, or failure. A cancellation racing admission must either be rejected before ownership or have its owned work joined and accounting released. Callback captures and uncooperative host providers/sinks remain host-owned; cancellation is cooperative and no bounded wall-clock completion is promised.

The sink is awaited for each ordered Core frame. Normal successful request exchange requires one terminal response accepted by the sink; failed or cancelled exchanges may deliver none. A throwing or disconnected sink receives no invented terminal or retry. Existing EventPolicy limits, replaceable events, deadlines, request budgets and error distinctions are retained. The session does not buffer a second unbounded event queue.

## Graceful subscriptions and close

`finishSubscriptions()` requests Core's origin-specific closure of subscriptions already registered for this session; it does not close the session, cancel ordinary exchanges, or wait for callbacks and terminal delivery. A concurrent not-yet-registered listen may miss that snapshot. To observe graceful completion, the caller waits for the associated exchanges before calling `close()`. Calling `close()` first, or racing it with graceful delivery, is cancellation and does not guarantee the graceful notification or terminal frame. At most one `finishSubscriptions()` control operation may be in flight; a concurrent call immediately returns `saturated`. The accepted operation remains tracked until its server call returns, including across close; no operation may reopen the session.

The first non-reentrant `close()` atomically changes open to closing, rejects new and queued work, cancels and joins only this session's active exchanges and inspections, discards unconsumed tickets, performs origin-specific subscription cleanup, then marks closed. It never calls server-wide `stopAdmission`, `closeSubscriptions()` or `revokeSubscriptions`. Concurrent and repeated close callers join the same completion; cancellation of a close waiter does not abort shared teardown. No timeout or success is invented if a host callback does not cooperate.

A `close()` called from the session's own active receive callback, including a task inheriting its exchange context, throws `reentrantClose` **before** changing the session state. To avoid a second capacity deadlock, an `exchange()` entered from that same inherited callback context fails immediately with `reentrantExchange`; another session is unaffected. The caller must initiate closure or a same-session exchange from an independent context after returning from the callback. This conservative policy includes inherited child-task contexts and is part of the narrowly admitted development contract. It does not detect arbitrary host-created dependency cycles, including detached tasks awaited by their own callbacks. `finishSubscriptions()` only requests closure and does not join that callback.

## Required RED/GREEN and review

The pre-admission review required the exact candidate API, UUID origin choice, implementation and test results. The implementation evidence includes real `Client` plus `Server` witnesses: two sessions sharing principal and IDs; two clients accidentally sharing a session; concurrent requests and duplicate IDs; close versus admission/inspection/queue/dispatch; repeated and concurrent close including cancelled waiters; callback-reentrant close and exchange, plus calls to a different session; graceful and cancelled subscription termination; notification non-admission; byte/count saturation and ticket discard; exact scalar IDs; slow/throwing sinks; cancellation and joins with all applicable counters back at baseline. Include explicit uncooperative-callback behavior without claiming forced cancellation. Preserve test-first RED, use the canonical engines, and rerun legacy STDIO/HTTP semantics. Root builds, external consumers, minimum-runtime and RC1 qualification remain separate gates.
