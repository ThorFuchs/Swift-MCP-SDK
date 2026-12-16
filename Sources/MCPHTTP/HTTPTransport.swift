// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import BasicContainers
import HummingbirdCore
import HummingbirdTLS
import HTTPTypes
import NIOCore
import NIOHTTPTypes
import NIOSSL
import Logging
import JSON
import MCPProtocol
import MCPServer

private protocol HTTPGracefulListener: Sendable {
    func run() async throws
    func shutdownGracefully() async throws
}
extension HummingbirdCore.Server: HTTPGracefulListener {}

private func makeHTTPListener<C:ServerChildChannel>(_ child:C, configuration:HummingbirdCore.ServerConfiguration,
    onServerRunning:@escaping @Sendable (any Channel) async -> Void,
    eventLoopGroup:any EventLoopGroup, logger:Logger) -> any HTTPGracefulListener {
    HummingbirdCore.Server(childChannelSetup:child,configuration:configuration,onServerRunning:onServerRunning,
        eventLoopGroup:eventLoopGroup,logger:logger)
}

/// One-shot transport with a caller-owned run lifetime. Construction does not
/// create a concrete listener (D11). Shutdown joins accepted-channel handlers.
public actor HTTPTransport {
    public enum Security: Sendable {
        /// Anonymous, literal-loopback development endpoint. Credentials are refused.
        case loopbackDevelopment(VerifiedPrincipal)
        /// TLS protected resource, including optional host metadata routing.
        case protectedResource(any HTTPAccessPolicy, HTTPServerTLSIdentity)
        /// Explicit local IPC: plain HTTP on 127.0.0.1 or ::1 only, with a host-owned
        /// bearer verifier/policy. Not an OAuth protected resource or a TLS waiver.
        /// Host token issuance, verification, scope and revocation remain host-owned.
        case loopbackProtected(any HTTPAccessPolicy)

        fileprivate var accessPolicy: (any HTTPAccessPolicy)? {
            switch self {
            case .loopbackDevelopment: nil
            case .protectedResource(let access, _), .loopbackProtected(let access): access
            }
        }
    }
    public enum ResponseMode: Sendable { case json, sse }
    public struct Configuration: Sendable {
        public let host: String, port: Int, admission: HTTPAdmission, authority: AuthorityPolicy
        public let security: Security, responseMode: ResponseMode
        public let connections: Int, headerBytes: Int, headerCount: Int
        public let ioMilliseconds: Int64, drainMilliseconds: Int64
        public init(host: String = "127.0.0.1", port: Int = 0, admission: HTTPAdmission? = nil,
                    authority: AuthorityPolicy, security: Security, responseMode: ResponseMode = .json,
                    connections: Int = 128, headerBytes: Int = 32_768, headerCount: Int = 128,
                    ioMilliseconds: Int64 = 30_000, drainMilliseconds: Int64 = 10_000) throws {
            guard !host.isEmpty, host.utf8.count <= 1024, (0...65535).contains(port),
                  (1...1024).contains(connections), (1...65536).contains(headerBytes),
                  (1...256).contains(headerCount), (1...120_000).contains(ioMilliseconds),
                  (1...30_000).contains(drainMilliseconds) else { throw HTTPAdmission.Failure.invalidConfiguration }
            switch security {
            case .loopbackDevelopment, .loopbackProtected:
                guard host == "127.0.0.1" || host == "::1" else { throw HTTPAdmission.Failure.invalidConfiguration }
            case .protectedResource: break
            }
            self.host = host; self.port = port; self.admission = try admission ?? HTTPAdmission()
            self.authority = authority; self.security = security; self.responseMode = responseMode
            self.connections = connections; self.headerBytes = headerBytes; self.headerCount = headerCount
            self.ioMilliseconds = ioMilliseconds; self.drainMilliseconds = drainMilliseconds
        }
    }
    public struct Address: Sendable { public let host: String; public let port: Int; public let tls: Bool }
    private enum Completion:Sendable { case listener, ready, stopped }
    private enum State { case idle, running, stopping, stopped }
    private var state = State.idle
    private let server: MCPServer.Server, configuration: Configuration
    private let stop: AsyncStream<Void>, signal: AsyncStream<Void>.Continuation
    private let requests = HTTPRequestOwners()
    private let makeEventLoops: @Sendable () -> HTTPEventLoopOwner
    private let makeChannelTracker: @Sendable (Int) -> HTTPChannelTracker
    private let observeBoundChannel: @Sendable (any Channel) -> Void
    private let listenerLogger: Logger
    private let observeBodyWrite: HTTPBodyWriteObserver?
    private let writeTrace: HTTPWriteTrace?
    public init(server: MCPServer.Server, configuration: Configuration) throws {
        guard configuration.admission.maximumBodyBytes <= server.configuration.messageBytes else { throw HTTPAdmission.Failure.invalidConfiguration }
        self.server = server; self.configuration = configuration
        self.makeEventLoops = { HTTPEventLoopOwner() }; self.makeChannelTracker = { HTTPChannelTracker(limit:$0) }
        self.observeBoundChannel = { _ in }; self.listenerLogger = Logger(label:"MCPHTTP")
        self.observeBodyWrite = nil
        self.writeTrace = nil
        let pair = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1)); stop = pair.stream; signal = pair.continuation
    }
    // Internal injection lets the same listener/TLS implementation be exercised
    // with an owned NIOTS group on macOS, where production uses POSIX.
    init(server: MCPServer.Server, configuration: Configuration,
         makeEventLoops: @escaping @Sendable () -> HTTPEventLoopOwner,
         observeBoundChannel: @escaping @Sendable (any Channel) -> Void,
         listenerLogger: Logger = Logger(label:"MCPHTTP"),
         makeChannelTracker: @escaping @Sendable (Int) -> HTTPChannelTracker = { HTTPChannelTracker(limit:$0) },
         observeBodyWrite: HTTPBodyWriteObserver? = nil, writeTrace: HTTPWriteTrace? = nil) throws {
        guard configuration.admission.maximumBodyBytes <= server.configuration.messageBytes else { throw HTTPAdmission.Failure.invalidConfiguration }
        self.server = server; self.configuration = configuration
        self.makeEventLoops = makeEventLoops; self.makeChannelTracker = makeChannelTracker
        self.observeBoundChannel = observeBoundChannel; self.listenerLogger = listenerLogger
        self.observeBodyWrite = observeBodyWrite
        self.writeTrace = writeTrace
        let pair = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1)); stop = pair.stream; signal = pair.continuation
    }
    public struct Activity:Sendable { public let connections:Int, requests:Int; public let writeTimeouts:UInt64 }
    public var activity:Activity { get async { await requests.activity } }
    public func shutdown() { if state == .running { state = .stopping; signal.yield(()); signal.finish() } }
    public func run(ready: @escaping @Sendable (Address) async throws -> Void) async throws {
        guard state == .idle else { throw CoreFailure.duplicate }
        state = .running
        defer { state = .stopped; signal.finish() }
        let tls: Bool
        let handler = MCPHTTPRequestHandler(server:server,configuration:configuration,owners:requests,observeBodyWrite:observeBodyWrite,writeTrace:writeTrace)
        let http = HTTP1Channel(responder: { request, writer, channel in
            try await handler.handle(request:request, responseSender:writer, channel:channel)
        }, configuration: .init(additionalChannelHandlers:[RejectRequestTrailers()],
            idleTimeout:.milliseconds(configuration.ioMilliseconds),
            httpDecoderConfiguration:.init(maxHeaderFieldSize:configuration.headerBytes,
                maxHeaderListSize:configuration.headerBytes,maxHeaderFieldCount:configuration.headerCount)))
        let channels = makeChannelTracker(configuration.connections)
        let child: any ServerChildChannel
        switch configuration.security {
        case .loopbackDevelopment, .loopbackProtected:
            tls = false
            child = LimitedHTTPChannel(base:http,owners:requests,channels:channels,limit:configuration.connections,writeTrace:writeTrace)
        case .protectedResource(_, let credentials):
            tls = true
            let limited = LimitedHTTPChannel(base:http,owners:requests,channels:channels,limit:configuration.connections,
                writeTrace:writeTrace,completesTLSClose:true)
            child = try TLSChannel(limited,tlsConfiguration:credentials.configuration)
        }
        let addresses = AsyncStream<NIOCore.SocketAddress>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let eventLoops = makeEventLoops()
        let observeBoundChannel = self.observeBoundChannel
        let listener = makeHTTPListener(child,configuration:.init(address:.hostname(configuration.host,port:configuration.port)),
            onServerRunning: { channel in
                observeBoundChannel(channel)
                if let address = channel.localAddress { addresses.continuation.yield(address) }
                addresses.continuation.finish()
            }, eventLoopGroup:eventLoops.group,logger:listenerLogger)
        do {
            try await withThrowingTaskGroup(of:Completion.self) { group in
                group.addTask { try await listener.run(); return .listener }
                group.addTask { [requests] in
                    var iterator = addresses.stream.makeAsyncIterator()
                    guard let bound = await iterator.next(), let host = bound.ipAddress, let port = bound.port else { throw CoreFailure.invalidPolicy }
                    await requests.bind(bound)
                    try await ready(.init(host:host,port:port,tls:tls))
                    return .ready
                }
                group.addTask { [stop, requests, server, configuration] in
                    for await _ in stop { break }
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if channels.observesPhasesForTest { channels.tracePhaseForTest("requests.stop.enter",await requests.count) }
                    #endif
                    await requests.stop(server:server)
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if channels.observesPhasesForTest { channels.tracePhaseForTest("requests.stop.return",await requests.count) }
                    #endif
                    let deadline = ContinuousClock.now.advanced(by:.milliseconds(configuration.drainMilliseconds))
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if channels.observesPhasesForTest { channels.tracePhaseForTest("requests.drain.start",await requests.count) }
                    #endif
                    let drain = try await requests.waitForDrain(until:deadline)
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if channels.observesPhasesForTest {
                        channels.tracePhaseForTest(drain == .completed ? "requests.drain.completed" : "requests.drain.expired",await requests.count)
                        channels.tracePhaseForTest("requests.drain.end",await requests.count)
                    }
                    channels.tracePhaseForTest("channels.closeAll.enter")
                    #else
                    _ = drain
                    #endif
                    channels.closeAll()
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if channels.observesPhasesForTest { channels.tracePhaseForTest("channels.closeAll.return",channels.testSnapshot.reservations.count) }
                    channels.tracePhaseForTest("listener.graceful.enter")
                    #endif
                    try await listener.shutdownGracefully()
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    channels.tracePhaseForTest("listener.graceful.return")
                    #endif
                    return .stopped
                }
                defer { group.cancelAll() }
                while let result = try await group.next() { if result != .ready { break } }
            }
        } catch {
            let operationError = error
            #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
            channels.tracePhaseForTest("eventLoops.shutdown.enter")
            #endif
            do {
                try await eventLoops.shutdown()
                #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                channels.tracePhaseForTest("eventLoops.shutdown.return")
                #endif
            } catch {
                #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                channels.tracePhaseForTest("eventLoops.shutdown.error")
                #endif
                throw HTTPEventLoopCleanupFailure(operationError:operationError,shutdownError:error)
            }
            throw operationError
        }
        #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
        channels.tracePhaseForTest("eventLoops.shutdown.enter")
        #endif
        try await eventLoops.shutdown()
        writeTrace?.record(.listenerJoined)
        #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
        channels.tracePhaseForTest("eventLoops.shutdown.return")
        #endif
    }
}

// Internal (not public API) so the actual owner election can be tested without
// relying on a scheduler race or a synthetic network writer.
actor HTTPRequestOwners {
    struct Identity: Sendable { let principal:VerifiedPrincipal, origin:ScalarText }
    private var channels:Set<UUID> = []
    private var writeTimeouts:UInt64 = 0
    var activity:HTTPTransport.Activity { .init(connections:channels.count,requests:active.count,writeTimeouts:writeTimeouts) }
    func writerTimedOut() { if writeTimeouts < UInt64.max { writeTimeouts += 1 } }
    // Reservation is independent of the listener's accept backpressure.
    func connect(limit:Int) -> UUID? {
        guard !Task.isCancelled, !stopped, channels.count < limit else { return nil }
        let token = UUID(); channels.insert(token); return token
    }
    func disconnect(_ token:UUID) { channels.remove(token) }
    private var active: [UUID:Identity] = [:]
    private var correlations:[UUID:RequestCorrelation] = [:]
    private var stopped = false
    private var drainElection: HTTPDrainElection?
    private var drainWake: HTTPCompletionSignal?
    private var bound:NIOCore.SocketAddress?
    func bind(_ address:NIOCore.SocketAddress) { bound = address }
    func isBound(_ endpoint:NIOCore.SocketAddress) -> Bool {
        guard let bound, bound.port == endpoint.port else { return false }
        return bound == endpoint || bound.ipAddress == "0.0.0.0" || bound.ipAddress == "::"
    }
    var count: Int { active.count }
    func insert(_ identity:Identity) throws -> UUID {
        guard !stopped else { throw CoreFailure.disconnected }
        let id = UUID(); active[id] = identity; return id
    }
    func attach(_ correlation:RequestCorrelation?,to id:UUID) { if let correlation { correlations[id] = correlation } }
    func remove(_ id:UUID) {
        active.removeValue(forKey:id); correlations.removeValue(forKey:id)
        if active.isEmpty { _ = observeDrain() }
    }
    private func observeDrain() -> HTTPDrainElection.Outcome? {
        if let outcome = drainElection?.observe(empty:active.isEmpty, at:.now) {
            drainWake?.signal()
            return outcome
        }
        return nil
    }
    func waitForDrain(until deadline:ContinuousClock.Instant) async throws -> HTTPDrainElection.Outcome {
        try Task.checkCancellation()
        guard stopped, drainElection == nil else { throw CoreFailure.invalidState }
        drainElection = HTTPDrainElection(deadline:deadline)
        let wake = HTTPCompletionSignal()
        drainWake = wake
        defer { drainWake = nil }
        if let outcome = observeDrain() { return outcome }
        try await wake.wait(until:deadline)
        guard let outcome = observeDrain() else { throw CoreFailure.invalidState }
        return outcome
    }
    func stop(server:MCPServer.Server) async {
        stopped = true
        for correlation in correlations.values { await server.closeSubscription(correlation) }
    }
}

// Tracks accepted channels before async handlers start, including incomplete TLS
// handshakes. The stop gate closes races with accepts while shutdown begins.
final class HTTPChannelTracker: Sendable {
    private struct State {
        var stopping = false
        var channels:[UUID:any Channel] = [:]
        var watchers:[UUID:AsyncStream<Void>.Continuation] = [:]
        #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
        var inserted = 0, removed = 0, rejectedAfterStop = 0, failedSetups = 0
        #endif
    }
    private let state = Mutex(State())
    private let limit:Int
    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
    struct TestSnapshot: Sendable {
        let stopping:Bool, reservations:Set<UUID>, watchers:Int
        let inserted:Int, removed:Int, rejectedAfterStop:Int, failedSetups:Int
    }
    private let afterInsert: (@Sendable (any Channel) -> Void)?
    private let afterStop: (@Sendable () -> Void)?
    private let phaseObserver: (@Sendable (String,Int?) -> Void)?
    let failSetupForTest:Bool
    init(limit:Int, afterInsert:(@Sendable (any Channel) -> Void)? = nil,
         afterStop:(@Sendable () -> Void)? = nil, failSetupForTest:Bool = false,
         phaseObserver:(@Sendable (String,Int?) -> Void)? = nil) {
        self.limit = limit; self.afterInsert = afterInsert; self.afterStop = afterStop
        self.failSetupForTest = failSetupForTest; self.phaseObserver = phaseObserver
    }
    var observesPhasesForTest:Bool { phaseObserver != nil }
    func tracePhaseForTest(_ phase:String,_ count:Int? = nil) { phaseObserver?(phase,count) }
    func recordSetupFailureForTest() { state.withLock { $0.failedSetups += 1 } }
    var testSnapshot:TestSnapshot { state.withLock { state in
        .init(stopping:state.stopping,reservations:Set(state.channels.keys),watchers:state.watchers.count,
              inserted:state.inserted,removed:state.removed,rejectedAfterStop:state.rejectedAfterStop,failedSetups:state.failedSetups)
    } }
    #else
    init(limit:Int) { self.limit = limit }
    #endif
    func subscribeStop() -> (UUID,AsyncStream<Void>) {
        let id = UUID(), pair = AsyncStream<Void>.makeStream()
        let subscribed = state.withLock { state in
            guard !state.stopping else { return false }
            state.watchers[id] = pair.continuation; return true
        }
        if !subscribed { pair.continuation.finish() }
        return (id,pair.stream)
    }
    func unsubscribeStop(_ id:UUID) {
        let signal = state.withLock { $0.watchers.removeValue(forKey:id) }
        signal?.finish()
    }
    func insert(_ channel:any Channel, writeTrace:HTTPWriteTrace? = nil) -> Bool {
        let id = UUID()
        let accepted = state.withLock { state in
            guard !state.stopping else {
                #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                state.rejectedAfterStop += 1
                #endif
                return false
            }
            guard state.channels.count < limit else { return false }
            state.channels[id] = channel
            #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
            state.inserted += 1
            #endif
            return true
        }
        if accepted {
            let traceKey = writeTrace.map { _ in ObjectIdentifier(channel) }
            let traceID = traceKey.flatMap { writeTrace?.accept($0) }
            #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
            afterInsert?(channel) // Deliberately outside the registry mutex.
            #endif
            channel.closeFuture.whenComplete { [self] result in
                let didRemove = state.withLock { state in
                    let removed = state.channels.removeValue(forKey:id)
                    #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
                    if removed != nil { state.removed += 1 }
                    #endif
                    return removed != nil
                }
                let succeeded: Bool
                switch result { case .success: succeeded = didRemove; case .failure: succeeded = false }
                if let traceKey { writeTrace?.release(traceKey,id:traceID,succeeded:succeeded) }
            }
        }
        return accepted
    }
    func closeAll() {
        let (channels,signals) = state.withLock { state in
            state.stopping = true
            let signals = Array(state.watchers.values); state.watchers.removeAll()
            return (Array(state.channels.values),signals)
        }
        #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
        afterStop?() // Deliberately outside the registry mutex.
        #endif
        for signal in signals { signal.finish() }
        for channel in channels { channel.close(promise:nil) }
    }
}

private struct LimitedHTTPChannel: ServerChildChannel {
    let base: HTTP1Channel, owners: HTTPRequestOwners, channels: HTTPChannelTracker, limit: Int
    let writeTrace: HTTPWriteTrace?
    var completesTLSClose = false
    func setup(channel:any Channel, logger:Logger) -> EventLoopFuture<HTTP1Channel.Value> {
        guard channels.insert(channel,writeTrace:writeTrace) else {
            channel.close(promise:nil)
            return channel.eventLoop.makeFailedFuture(CoreFailure.disconnected)
        }
        if completesTLSClose {
            // TLSChannel has already installed NIOSSL; bracket it before HTTP handlers.
            let socket = TLSCloseSocketSide()
            do {
                try channel.pipeline.syncOperations.addHandler(socket,position:.first)
                try channel.pipeline.syncOperations.addHandler(TLSCloseCompletion(socket:socket),position:.last)
            } catch {
                channel.close(promise:nil)
                return channel.eventLoop.makeFailedFuture(error)
            }
        }
        #if DEBUG || CPW03_D5_TLS_DIAGNOSTIC
        if channels.failSetupForTest {
            channels.recordSetupFailureForTest()
            channel.close(promise:nil)
            return channel.eventLoop.makeFailedFuture(CoreFailure.disconnected)
        }
        #endif
        return base.setup(channel:channel,logger:logger)
    }
    func handle(value:HTTP1Channel.Value,logger:Logger) async {
        guard let token = await owners.connect(limit:limit) else {
            do { try await value.executeThenClose { _, _ in } }
            catch { logger.debug("Rejected connection closed: \(error)") }
            return
        }
        writeTrace?.record(.connectionEntered,owner:token)
        let (watch,stop) = channels.subscribeStop()
        defer { channels.unsubscribeStop(watch); writeTrace?.record(.stopWatcherReleased,owner:token) }
        await withTaskGroup(of:Void.self) { group in
            group.addTask { await base.handle(value:value,logger:logger) }
            group.addTask { for await _ in stop {} }
            _ = await group.next()
            group.cancelAll()
        }
        await owners.disconnect(token)
        writeTrace?.record(.connectionReleased,owner:token)
    }
}

/// Completes an SDK-initiated TLS close once the peer's input has ended.
///
/// Hummingbird enables `allowRemoteHalfClosure` on child channels. With that option,
/// NIOSSL 2.38.1 (`doDecodeData`, `zeroReturn` while `.closing`) only fires
/// `ChannelEvent.inputClosed` for the peer's CloseNotify and leaves the socket open
/// until its own `shutdownTimeout` (5 s) elapses, which exceeds the service drain
/// budget. Once this server has requested the full close (our CloseNotify is queued
/// by NIOSSL) and the peer's input has ended, the TLS exchange has nothing left to
/// wait for, so the socket is closed below NIOSSL. Peers that never end their input
/// still fall back to NIOSSL's timeout; nothing is shortened or retried.
private final class TLSCloseSocketSide: ChannelOutboundHandler, @unchecked Sendable {
    typealias OutboundIn = NIOAny
    // Event-loop confined: set in handlerAdded/handlerRemoved, used only on the loop.
    private var context: ChannelHandlerContext?
    func handlerAdded(context:ChannelHandlerContext) { self.context = context }
    func handlerRemoved(context:ChannelHandlerContext) { self.context = nil }
    func closeSocket() {
        guard let context else { return }
        context.eventLoop.preconditionInEventLoop()
        context.close(mode:.all,promise:nil)
    }
}
private final class TLSCloseCompletion: ChannelDuplexHandler, @unchecked Sendable {
    typealias InboundIn = NIOAny
    typealias OutboundIn = NIOAny
    // Event-loop confined state of one channel's pipeline.
    private let socket: TLSCloseSocketSide
    private var closeRequested = false, inputEnded = false, completed = false
    init(socket:TLSCloseSocketSide) { self.socket = socket }
    func close(context:ChannelHandlerContext, mode:CloseMode, promise:EventLoopPromise<Void>?) {
        if mode == .all { closeRequested = true }
        context.close(mode:mode,promise:promise)
        completeIfReady()
    }
    func userInboundEventTriggered(context:ChannelHandlerContext, event:Any) {
        if let event = event as? ChannelEvent, event == .inputClosed { inputEnded = true }
        context.fireUserInboundEventTriggered(event)
        completeIfReady()
    }
    private func completeIfReady() {
        guard closeRequested, inputEnded, !completed else { return }
        completed = true
        socket.closeSocket()
    }
}

/// Hummingbird's request body sequence discards trailers; reject them before it does.
private final class RejectRequestTrailers: ChannelInboundHandler, RemovableChannelHandler, Sendable {
    private struct State: Sendable { var closed = false; var watcher: HTTPMailboxCancellation? }
    private let state = Mutex(State())
    typealias InboundIn = NIOHTTPTypes.HTTPRequestPart
    func watch(_ watcher: HTTPMailboxCancellation) {
        let closed = state.withLock { state in state.watcher = watcher; return state.closed }
        if closed { watcher.signal() }
    }
    func unwatch() { state.withLock { $0.watcher = nil } }
    private func signalClose() {
        let watcher = state.withLock { state in state.closed = true; return state.watcher }
        watcher?.signal()
    }
    func userInboundEventTriggered(context:ChannelHandlerContext,event:Any) {
        if let event = event as? ChannelEvent, event == .inputClosed { signalClose() }
        context.fireUserInboundEventTriggered(event)
    }
    func channelInactive(context:ChannelHandlerContext) {
        signalClose()
        context.fireChannelInactive()
    }
    func channelRead(context:ChannelHandlerContext,data:NIOAny) {
        if case .end(let trailers) = unwrapInboundIn(data), let trailers, !trailers.isEmpty {
            context.fireErrorCaught(HTTPAdmission.Failure.malformed)
            context.close(promise:nil)
            return
        }
        context.fireChannelRead(data)
    }
}
private struct HTTPConnectionComplete:Error {}

private struct MCPHTTPRequestHandler {
    let server:MCPServer.Server, configuration:HTTPTransport.Configuration, owners:HTTPRequestOwners
    let observeBodyWrite: HTTPBodyWriteObserver?
    let writeTrace: HTTPWriteTrace?
    func handle(request:HummingbirdCore.Request, responseSender:consuming HummingbirdCore.ResponseWriter,
                channel:any Channel) async throws {
        var sender = Optional(responseSender)
        let scope = writeTrace?.scope(ObjectIdentifier(channel))
        writeTrace?.record(.exchangeEntered,scope:scope)
        defer { writeTrace?.record(.exchangeExited,scope:scope) }
        let writeTimedOut: @Sendable () async -> Void = { [owners] in await owners.writerTimedOut() }
        let observation: (@Sendable (HTTPBodyWriteObservation) -> Void)?
        if let observeBodyWrite { observation = { event in observeBodyWrite(channel,event) } }
        else { observation = nil }
        let disconnect = try await channel.pipeline.handler(type:RejectRequestTrailers.self).get()
        var bodyRead = false
        do {
            guard request.head.headerFields.count <= configuration.headerCount,
                  (request.head.authority?.utf8.count ?? 0) <= 1024, (request.head.path?.utf8.count ?? 0) <= 8192 else { throw HeaderFailure.tooLarge }
            let headers = try HeaderFields(request.head.headerFields.map { .init($0.name.rawName,$0.value) },
                maximumCount:configuration.headerCount,maximumBytes:configuration.headerBytes,allowObsoleteText:true)
            guard !request.head.headerFields.contains(where:{ $0.name.rawName.lowercased() == "host" }), let host = request.head.authority, let local = channel.localAddress else {
                throw AuthorityPolicy.Failure.forbidden
            }
            guard await owners.isBound(local) else { throw AuthorityPolicy.Failure.forbidden }
            // No forwarded header changes either the peer, local bind, Host or Origin.
            let requestOrigin:String?
            do { requestOrigin = try headers.uniqueValue("Origin") } catch { throw AuthorityPolicy.Failure.forbidden }
            try configuration.authority.validate(authority:host,origin:requestOrigin,boundPort:local.port ?? -1)
            if case .protectedResource(let access, _) = configuration.security,
               request.method == .get, let response = access.metadata(path:request.head.path ?? "") {
                let taken = sender.take()!
                writeTrace?.record(.senderTaken,scope:scope)
                try await response.send(taken, channel: channel,
                                        ioMilliseconds: configuration.ioMilliseconds,
                                        onTimeout: writeTimedOut, observe: observation, trace:writeTrace, scope:scope)
                return
            }
            try configuration.admission.validate(method:request.method.rawValue,path:request.head.path ?? "",headers:headers)
            let principal:VerifiedPrincipal
            switch configuration.security {
            case .loopbackDevelopment(let anonymous):
                // Credentials are not silently ignored in an anonymous endpoint.
                guard try headers.uniqueValue("Authorization") == nil else { throw AuthorityPolicy.Failure.forbidden }
                principal = anonymous
            case .protectedResource(let access, _):
                principal = try await authenticate(access,headers:headers)
            case .loopbackProtected(let access):
                // Reject missing, unsupported or malformed credentials before invoking
                // the host policy. The policy still verifies the actual token on every
                // request; no anonymous fallback and no OAuth metadata route.
                do { _ = try HTTPBearerCredentials.token(in: headers) }
                catch HTTPBearerCredentials.Failure.missingToken {
                    throw HTTPAccessFailure(response:try .init(status:401,fields:[.init("WWW-Authenticate","Bearer")]))
                } catch HTTPBearerCredentials.Failure.invalidRequest {
                    throw HTTPAccessFailure(response:try .init(status:400,fields:[.init("WWW-Authenticate",#"Bearer error="invalid_request""#)]))
                }
                principal = try await authenticate(access,headers:headers)
            }
            let origin = ScalarText(host.lowercased() + "|" + (try headers.uniqueValue("Origin") ?? ""))
            let owner = try await owners.insert(.init(principal:principal,origin:origin))
            writeTrace?.record(.ownerAttached,scope:scope,owner:owner)
            do {
                let bytes = try await HTTPRequestReader.collect(request.body,maximumBytes:configuration.admission.maximumBodyBytes)
                bodyRead = true
                // HTTP core defines no client notifications. Reject without invoking
                // stdio cancellation/control behavior or making a JSON-RPC attempt.
                let ingress = try await server.inspectIngress(bytes,principal:principal,origin:origin,acceptNotifications:false,responseCopyMultiplier:4,responseFixedWork:UInt64(min(server.configuration.deadlineMilliseconds,configuration.ioMilliseconds) / 10 + 258))
                switch ingress {
                case .notification:
                    let taken = sender.take()!
                    writeTrace?.record(.senderTaken,scope:scope)
                    try await HTTPStaticResponse(status:400).send(taken, channel: channel,
                        ioMilliseconds: configuration.ioMilliseconds, onTimeout: writeTimedOut, observe: observation, trace:writeTrace, scope:scope)
                case .request(let ticket):
                    await owners.attach(ticket.correlation,to:owner)
                    let mailbox = HTTPResponseMailbox(maximumBytes:server.configuration.resultBytes)
                    disconnect.watch(mailbox.cancellation)
                    defer { disconnect.unwatch() }
                    let envelopeValidation:RequestEnvelopeValidator = { raw,budget in
                        try await budget.consume(UInt64(bytes.count) * 2 + UInt64(headers.logicalBytes) * 4 + UInt64(server.configuration.deadlineMilliseconds / 10 + 2) * 2 + 256)
                        guard let object = raw.objectValue, object["jsonrpc"]?.stringValue == "2.0", let requestID = object["id"],(try? RequestID(requestID)) != nil,
                              object["result"] == nil, object["error"] == nil,
                              let method = object["method"]?.stringValue,
                              let params = object["params"]?.objectValue,
                              let version = params["_meta"]?.objectValue?[ProtocolMetadata.protocolVersion]?.stringValue else { return }
                        let name = HeaderFields.mirroredNameField(for:method).flatMap { params[$0]?.stringValue }
                        do { try headers.validateMirrors(version:version,method:method,name:name) }
                        catch { throw RequestMirrorFailure.mismatch }
                    }
                    let validation:RequestIngressValidator = { request,budget in
                        try await budget.consume(UInt64(headers.logicalBytes) * 2 + 256)
                        if let access = configuration.security.accessPolicy {
                            if let method = WireMethod(rawValue:request.method.description) {
                                let name = method.mirroredNameField.flatMap { request.params[$0]?.stringValue }.map(ScalarText.init)
                                try access.authorize(principal,method:method,name:name)
                            } else { try access.authorizeSupplemental(principal, method: request.method) }
                        }
                    }
                    let scopes:RequestScopeValidator = { required,budget in
                        try await budget.consume(UInt64(required.reduce(0) { $0 + $1.description.utf8.count + 1 }) * 4 + 64)
                        if let access = configuration.security.accessPolicy {
                            try access.authorize(principal,requiredScopes:required)
                        }
                    }
                    let mirror:RequestMirrorValidator = { declarations,arguments,budget in
                        let value:JSON
                        switch arguments { case .value(let v):value = v; default:value = .null }
                        do { try await ToolHeaderMapping(declarations).validate(arguments:value,headers:headers,budget:budget) }
                        catch let error as HeaderFailure where error != .tooLarge && error != .invalidLimit { throw RequestMirrorFailure.mismatch }
                    }
                    let headerMethod = try? headers.value("Mcp-Method")
                    let streaming = configuration.responseMode == .sse || headerMethod == WireMethod.listen.rawValue
                    do {
                    async let producer:Void = produce(server:server,ticket:ticket,mailbox:mailbox,streaming:streaming,validate:validation,validateEnvelope:envelopeValidation,validateScopes:scopes,mirror:mirror,scope:scope)
                    async let cancelled:Void = monitor(mailbox, channel: channel, scope:scope)
                    do {
                        if let first = try await mailbox.next() {
                            var head = HTTPResponse(status:.init(code:first.status))
                            head.headerFields[.contentType] = streaming && first.status == 200 ? "text/event-stream" : "application/json"
                            head.headerFields[.cacheControl] = "no-store"
                            if streaming && first.status == 200 { head.headerFields[HTTPField.Name("X-Accel-Buffering")!] = "no" }
                            let taken = sender.take()!
                            writeTrace?.record(.senderTaken,scope:scope)
                            let writer = try await HTTPResponseHeadWriter.write(taken, head: head,
                                channel: channel, ioMilliseconds: configuration.ioMilliseconds,
                                onTimeout: writeTimedOut, observe: observation, trace:writeTrace, scope:scope)
                            // The opaque upstream body writer is not publicly Sendable.
                            // Keep head and body in this request task; producer and
                            // channel-closing monitor remain structured children.
                            try await HTTPStreamWriter.write(writer,first:first,streaming:streaming && first.status == 200,mailbox:mailbox,maximumBytes:server.configuration.resultBytes,ioMilliseconds:configuration.ioMilliseconds,maximumTicks:Int(server.configuration.deadlineMilliseconds / 10 + 2),observeBodyWrite:observation,trace:writeTrace,scope:scope)
                            // Preserve failure election even if finish raced with fail().
                            try await mailbox.waitForCompletion()
                        }
                        try await producer
                        mailbox.cancel(); await cancelled
                    } catch {
                        await mailbox.fail(); mailbox.cancel()
                        throw error
                    }
                    } catch {
                        writeTrace?.record(.childrenJoined,scope:scope)
                        throw error
                    }
                    writeTrace?.record(.childrenJoined,scope:scope)
                }
            } catch { await owners.remove(owner); writeTrace?.record(.ownerRemoved,scope:scope,owner:owner); throw error }
            await owners.remove(owner)
            writeTrace?.record(.ownerRemoved,scope:scope,owner:owner)
            if try headers.value("Connection")?.split(separator:",").contains(where:{ $0.trimmingCharacters(in:.whitespaces).lowercased() == "close" }) == true { throw HTTPConnectionComplete() }
        } catch {
            // Once a head is sent, failure aborts the exchange. Never send a second head.
            guard let responseSender = sender.take() else { throw error }
            writeTrace?.record(.senderTaken,scope:scope)
            let response:HTTPStaticResponse
            if let rejection = error as? HTTPAccessFailure { response = rejection.response }
            else if error is AuthorityPolicy.Failure { response = try .init(status:403) }
            else if let rejection = error as? HTTPAdmission.Failure {
                response = try .init(status:rejection.statusCode,fields:rejection == .methodNotAllowed ? [.init("Allow","POST")] : [])
            } else if error is HeaderFailure { response = try .init(status:400) }
            else { throw error }
            // A rejection before the body was read leaves it on the connection, so the
            // connection cannot carry another request. Say so instead of letting a client
            // reuse it and fail ("other side closed"), then end it deliberately.
            let unread = !bodyRead
            try await response.send(responseSender, closing:unread, channel:channel,
                                    ioMilliseconds:configuration.ioMilliseconds,
                                    onTimeout:writeTimedOut, observe:observation, trace:writeTrace, scope:scope)
            if unread { throw HTTPConnectionComplete() }
        }
    }
    private func authenticate(_ access:any HTTPAccessPolicy,headers:HeaderFields) async throws -> VerifiedPrincipal {
        try await withThrowingTaskGroup(of:VerifiedPrincipal.self) { group in
            group.addTask { try await access.authenticate(headers:headers) }
            group.addTask {
                try await Task.sleep(for:.milliseconds(configuration.ioMilliseconds))
                // An unavailable verifier is not evidence of invalid credentials.
                throw HTTPAccessFailure(response:try .init(status:503))
            }
            defer { group.cancelAll() }
            guard let principal = try await group.next() else { throw CoreFailure.disconnected }
            return principal
        }
    }
    private func produce(server:MCPServer.Server,ticket:AdmittedIngress,mailbox:HTTPResponseMailbox,streaming:Bool,
                         validate:@escaping RequestIngressValidator,validateEnvelope:@escaping RequestEnvelopeValidator,validateScopes:@escaping RequestScopeValidator,mirror:@escaping RequestMirrorValidator, scope:HTTPWriteTrace.Scope?) async throws {
        writeTrace?.record(.producerEntered,scope:scope)
        defer { writeTrace?.record(.producerExited,scope:scope) }
        do { try await server.dispatchEvents(ticket,mode:streaming ? .http : nil,validate:validate,validateEnvelope:validateEnvelope,validateScopes:validateScopes,mirror:mirror,observeError:{ await mailbox.observeError($0) },diagnosticTransport:.http) { try await mailbox.send($0) } }
        catch { await mailbox.finish(); throw error }
        await mailbox.finish()
    }
    private func monitor(_ mailbox:HTTPResponseMailbox, channel: any Channel, scope:HTTPWriteTrace.Scope?) async {
        writeTrace?.record(.monitorEntered,scope:scope)
        defer { writeTrace?.record(.monitorExited,scope:scope) }
        await withTaskGroup(of:Void.self) { group in
            group.addTask { for await _ in mailbox.cancellation.stream { break } }
            group.addTask {
                let lifetime = ContinuousClock.now.advanced(by:.milliseconds((server.configuration.deadlineMilliseconds / 10 + 2) * 10))
                while !Task.isCancelled {
                    switch await mailbox.monitorStep(until:lifetime,writeTimeout:.milliseconds(configuration.ioMilliseconds)) {
                    case .settled:
                        return
                    case .writeExpired(let expiry):
                        // Fail the logical owner AND close the physical write path.
                        // A suspended NIO writer must not retain a channel after the
                        // mailbox deadline. The owning request awaits the write directly.
                        if let evidence = expiry.evidence { evidence.record(.deadlineCloseRequested) }
                        else { writeTrace?.record(.otherCloseRequested,scope:scope) }
                        channel.close(promise:nil)
                        await owners.writerTimedOut()
                        expiry.evidence?.record(.timeoutHookReturned)
                        return
                    case .lifetimeExpired:
                        writeTrace?.record(.otherCloseRequested,scope:scope)
                        channel.close(promise:nil)
                        return
                    case .wait(let wake, let deadline):
                        do { try await wake.wait(until:deadline) } catch { return }
                    }
                }
            }
            await group.next(); group.cancelAll()
        }
        if await mailbox.failIfPending() { writeTrace?.record(.otherCloseRequested,scope:scope); channel.close(promise:nil) }
    }
}
