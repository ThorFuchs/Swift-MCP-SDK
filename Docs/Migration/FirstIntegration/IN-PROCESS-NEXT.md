# Direct in-process transport: implementation boundary

The planned `MCPInProcess` product is not yet implemented. Its production API and ownership contract require review; the inherited SDK can proceed independently.

The transport must use the existing `MCPClient.ClientTransport` and `MCPServer.Server` engines directly, without sockets, subprocesses or a dependency on the testing-only `MCPServerTesting` loopback. The host supplies verified identity and a session-specific origin. The session owns its exchanges and joins their cancellation before closing only its own subscriptions; it must not stop admission or close subscriptions globally on a shared server. Delivery must preserve ordered notifications, exactly one terminal response, bounded backpressure, errors and cancellation.

The current Core source exposes `Server.inspectIngress`, `Server.dispatchEvents` and `closeSubscriptions(for:origin:)`. `Dispatcher` creates the event channel only for a non-nil `DeliveryMode`; the public enum currently offers `.stdio` and `.http`. `mode: nil` is diagnosed as in-process but does not enable that channel. An implementation therefore needs explicit review of a direct event-delivery seam and diagnostic identity; it must not silently equate the production transport with HTTP or the testing loopback, or change a protected public API to force a build.

Test-first work should exercise a real Core server and client: identity/origin isolation, request/response and ordered event delivery, a blocked sink with bounded backpressure, cancellation and joined teardown, and closing one session without stopping another. The implementation and new public product should be admitted only after the ownership and event-delivery boundary is decided and the tests pass on the actual integrated graph.
