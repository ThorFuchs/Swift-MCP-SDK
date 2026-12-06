# S07 proposal: production in-process session contract

**Status: PROPOSED — independent review and maintainer approval required.** This is a concrete public API candidate, not an implemented product or an admission of the package-scoped seam. It targets the SDK integration source at `0aabf660515024959b22e03dcf5ee49b3451d8e1`, tree `f473903b62cd89c88ac1ea3344e692a7ce4b166d`, with direct-delivery code at `ce6cec086c87b368ca533b1d926f5bf101d6b03f`. Reassess against any reviewed successor. The [Core seam evidence](DIRECT-EVENT-RESULTS.md) does not test the session contract below.

## Proposed public surface

A new `MCPInProcess` product depends on the existing `MCPClient`, `MCPServer` and `MCPProtocol` modules, never `MCPServerTesting`, HTTP or STDIO. Proposed spelling and defaults for review:

```swift
public actor InProcessSession: ClientTransport {
    public struct Limits: Sendable {
        public init(maximumActiveExchanges: Int = 16,
                    maximumQueuedExchanges: Int = 16,
                    maximumRetainedRequestBytes: Int = 16_777_216) throws
    }
    public enum Failure: Error, Sendable, Equatable {
        case invalidLimits, closed, saturated, nonRequest, reentrantClose, reentrantExchange, originExhausted
    }
    public init(server: Server, principal: VerifiedPrincipal, limits: Limits? = nil) throws
    public func exchange(_ request: OutgoingRequest,
                         receive: @escaping @Sendable (Data) async throws -> Void) async throws
    public func finishSubscriptions() async throws
    public func close() async throws
}
```

This is a proposal, not source to copy as an implementation. The limits initializer validates active `1...1024`, queued `1...4096`, and retained bytes `1...268_435_456`, using checked arithmetic. `nil` means the shown defaults. These ceilings are proposed session limits, not new Core defaults; reviewers may choose smaller limits before API admission. The host supplies the already verified `VerifiedPrincipal`; the session does not authenticate caller metadata or infer identity from the request.

Each session generates one stable origin, with a process-unique namespace and non-repeating, overflow-checked counter, and never accepts a caller-controlled origin. Counter exhaustion fails construction rather than reusing an origin. This is isolation within a trusted process, not a secret or an authorization credential: a host with direct `Server` access must not deliberately reuse the reserved origin namespace. Two clients should use distinct sessions. In the current `Client`, each instance starts request IDs at 1; simultaneous reuse of the same ID in one session follows existing Core duplicate handling, not ID rewriting or cross-delivery.

## Ownership, admission and cancellation

`exchange` checks the open state and admits the call into a bounded per-session active/queue registry **before** any suspending inspection. FIFO applies to accepted waiters; a full queue or logical byte budget returns `saturated` without inspecting or invoking the sink. Accepted bodies are limited by the Core server's `messageBytes` and the session's aggregate retained-byte budget, including queued bodies. Before retaining an inspected `AdmittedIngress`, the session charges any additional `retainedBytes` beyond its existing body charge with checked arithmetic; if that reservation fails it discards the ticket and returns `saturated`. The implementation must account for the finite transient inspection result and Core buffers; the logical charge is not a promise about total process memory or caller-owned callback captures.

After every suspension, cancellation and close state are rechecked. The canonical `Server.inspectIngress` uses the session principal and origin with `acceptNotifications: false`, then the package-scoped direct-event seam consumes the returned ticket once. A notification disposition returns `nonRequest` and must have no cancellation-notification side effect. A malformed request that Core admits for an error response retains Core's existing behavior. `OutgoingRequest.body` is the wire authority; routing fields and `id` must not be used to replace the parsed principal, origin, Core request ID, or cancellation target. The transport does not introduce a second parser or protocol engine. The client continues to check response correlation.

The caller's task cancellation cancels and joins only its own accepted or queued exchange. The session owns and bounds every operation it starts; no detached work or unregistered inspect/dispatch task may escape closure. Unclaimed ingress is discarded exactly once on cancellation, saturation, close, or failure. A cancellation racing admission must either be rejected before ownership or have its owned work joined and accounting released. Callback captures and uncooperative host providers/sinks remain host-owned; cancellation is cooperative and no bounded wall-clock completion is promised.

The sink is awaited for each ordered Core frame. Normal successful request exchange requires one terminal response accepted by the sink; failed or cancelled exchanges may deliver none. A throwing or disconnected sink receives no invented terminal or retry. Existing EventPolicy limits, replaceable events, deadlines, request budgets and error distinctions are retained. The session does not buffer a second unbounded event queue.

## Graceful subscriptions and close

`finishSubscriptions()` requests Core's origin-specific closure of subscriptions already registered for this session; it does not close the session, cancel ordinary exchanges, or wait for callbacks and terminal delivery. A concurrent not-yet-registered listen may miss that snapshot. To observe graceful completion, the caller waits for the associated exchanges before calling `close()`. Calling `close()` first, or racing it with graceful delivery, is cancellation and does not guarantee the graceful notification or terminal frame. A session control operation accepted before close is tracked until its server call returns; no operation may reopen the session.

The first non-reentrant `close()` atomically changes open to closing, rejects new and queued work, cancels and joins only this session's active exchanges and inspections, discards unconsumed tickets, performs origin-specific subscription cleanup, then marks closed. It never calls server-wide `stopAdmission`, `closeSubscriptions()` or `revokeSubscriptions`. Concurrent and repeated close callers join the same completion; cancellation of a close waiter does not abort shared teardown. No timeout or success is invented if a host callback does not cooperate.

A `close()` called from the session's own active receive callback, including a task inheriting its exchange context, throws `reentrantClose` **before** changing the session state. To avoid a second capacity deadlock, an `exchange()` entered from that same inherited callback context fails immediately with `reentrantExchange`; another session is unaffected. The caller must initiate closure or a same-session exchange from an independent context after returning from the callback. This conservative policy is a proposed API tradeoff, including for inherited child-task contexts, and requires review. It does not detect arbitrary host-created dependency cycles, including detached tasks awaited by their own callbacks. `finishSubscriptions()` only requests closure and does not join that callback.

## Required RED/GREEN and review

Before implementation, independently review the public names, numeric limits, exact errors, process-wide origin allocation and graceful-close semantics. The implementation then needs real `Client` plus `Server` witnesses: two sessions sharing principal and IDs; two clients accidentally sharing a session; concurrent requests and duplicate IDs; close versus admission/inspection/queue/dispatch; repeated and concurrent close including cancelled waiters; callback-reentrant close and exchange, plus calls to a different session; graceful and cancelled subscription termination; notification non-admission; byte/count saturation and ticket discard; exact scalar IDs; slow/throwing sinks; cancellation and joins with all applicable counters back at baseline. Include explicit uncooperative-callback behavior without claiming forced cancellation. Preserve test-first RED, use the canonical engines, and rerun legacy STDIO/HTTP semantics. Root builds, external consumers, minimum-runtime and RC1 qualification remain separate gates.
