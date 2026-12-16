// SPDX-License-Identifier: Apache-2.0
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import Synchronization
import Testing
import JSON
import MCPProtocol
import MCPServer
@testable import MCPHTTP
import NIOCore
import MCPServiceLifecycle

// Test-only monotonic boundary receipts. These observe the original service and
// transport calls; they do not infer internal phases that are not exposed.
private final class LifecycleTrace: Sendable {
    private let start = ContinuousClock.now
    private let events = Mutex<[String]>([])
    let invocation = UUID().uuidString
    #if CPW03_D5_TLS_DIAGNOSTIC
    private let diagnostic = Mutex<[String]>([])
    func diagnosticMark(_ phase:String) {
        diagnostic.withLock { events in
            let elapsed = start.duration(to:.now).components
            let ns = elapsed.seconds * 1_000_000_000 + elapsed.attoseconds / 1_000_000_000
            var clock = timespec()
            let mono:Int64 = clock_gettime(CLOCK_MONOTONIC,&clock) == 0
                ? Int64(clock.tv_sec) * 1_000_000_000 + Int64(clock.tv_nsec) : -1
            events.append("D5_PHASE id=\(invocation) seq=\(events.count) ns=\(ns) mono_ns=\(mono) phase=\(phase)")
        }
    }
    #endif
    func mark(_ phase:String) {
        #if CPW03_D5_TLS_DIAGNOSTIC
        diagnosticMark(phase)
        #endif
        let elapsed = start.duration(to:.now)
        events.withLock { $0.append("\(elapsed) \(phase)") }
    }
    func dump(tls:Bool) {
        #if CPW03_D5_TLS_DIAGNOSTIC
        for entry in diagnostic.withLock({ $0 }) { print(entry) }
        #endif
        for entry in events.withLock({ $0 }) { print("LIFECYCLE_PHASE tls=\(tls) \(entry)") }
    }
}
private final class LifecycleChannelTrace: ChannelInboundHandler, Sendable {
    typealias InboundIn = any Channel
    let trace:LifecycleTrace
    init(_ trace:LifecycleTrace) { self.trace = trace }
    func channelRead(context:ChannelHandlerContext,data:NIOAny) {
        let child = unwrapInboundIn(data)
        trace.mark("child.accepted")
        child.closeFuture.whenComplete { [trace] result in trace.mark("child.closeFuture=\(result)") }
        context.fireChannelRead(data)
    }
}
#if CPW03_D5_TLS_DIAGNOSTIC
// Installed at registry acceptance, after TLSChannel.setup adds NIOSSL and
// before HTTP1Channel.setup. Both handlers are passive and forward every event
// and original promise unchanged. No wire data or keys are inspected.
private final class D5CloseObserver: ChannelDuplexHandler, Sendable {
    typealias InboundIn = ByteBuffer
    typealias OutboundIn = ByteBuffer
    let trace:LifecycleTrace
    let side:String
    init(_ trace:LifecycleTrace, side:String) { self.trace = trace; self.side = side }
    private func mark(_ phase:String) { trace.diagnosticMark("channel.\(side).\(phase)") }
    func close(context:ChannelHandlerContext,mode:CloseMode,promise:EventLoopPromise<Void>?) {
        mark("close.\(mode)")
        context.close(mode:mode,promise:promise)
    }
    func channelInactive(context:ChannelHandlerContext) {
        mark("inactive"); context.fireChannelInactive()
    }
    func userInboundEventTriggered(context:ChannelHandlerContext,event:Any) {
        // Avoid importing a transitive package or changing Package.swift.
        // Match only the pinned public enum and known cases, never arbitrary payloads.
        let kind = String(reflecting:type(of:event))
        if kind == "NIOTLS.TLSUserEvent" {
            let value = String(describing:event)
            if value == "shutdownCompleted" { mark("tls.shutdownCompleted") }
            else if value.hasPrefix("handshakeCompleted") { mark("tls.handshakeCompleted") }
            else { mark("tls.other") }
        } else if kind == "NIOCore.ChannelEvent" {
            if String(describing:event) == "inputClosed" { mark("inputClosed") }
        }
        context.fireUserInboundEventTriggered(event)
    }
    func errorCaught(context:ChannelHandlerContext,error:any Error) {
        mark("error.\(String(reflecting:type(of:error)))")
        context.fireErrorCaught(error)
    }
}
private final class D5RegistryProbe: Sendable {
    let count = Mutex(0), installed = Mutex(false)
    let trace:LifecycleTrace
    init(_ trace:LifecycleTrace) { self.trace = trace }
    func accepted(_ channel:any Channel) {
        let ordinal = count.withLock { n in n += 1; return n }
        trace.diagnosticMark("registry.accepted.\(ordinal)")
        guard ordinal == 1, channel.eventLoop.inEventLoop else {
            trace.diagnosticMark("registry.invalid"); return
        }
        do {
            try channel.pipeline.syncOperations.addHandler(D5CloseObserver(trace,side:"socket"),position:.first)
            try channel.pipeline.syncOperations.addHandler(D5CloseObserver(trace,side:"application"),position:.last)
            installed.withLock { $0 = true }
            trace.diagnosticMark("registry.observers.installed")
        } catch { trace.diagnosticMark("registry.observers.failed") }
        channel.closeFuture.whenComplete { [trace] result in
            switch result {
            case .success: trace.diagnosticMark("registry.child.closeFuture.success")
            case .failure: trace.diagnosticMark("registry.child.closeFuture.failure")
            }
        }
    }
}
#endif
private final class LifecycleClientFlag: Sendable {
    let value = Mutex(false), output = Mutex<URL?>(nil)
    func sawAcknowledgement() -> Bool {
        guard let url = output.withLock({ $0 }), let file = try? FileHandle(forReadingFrom:url) else { return false }
        defer { try? file.close() }
        guard let data = try? file.read(upToCount:16_384) else { return false }
        return String(decoding:data,as:UTF8.self).contains("notifications/subscriptions/acknowledged")
    }
}
private struct LifecycleAccess: HTTPAccessPolicy {
    let principal: VerifiedPrincipal
    func authenticate(headers:HeaderFields) async throws -> VerifiedPrincipal { principal }
    func authorize(_ principal:VerifiedPrincipal,method:WireMethod,name:ScalarText?) throws {}
    func metadata(path:String) -> HTTPStaticResponse? { nil }
}
private func lifecycleWait(_ predicate:@escaping @Sendable () async -> Bool) async throws {
    let end = ContinuousClock.now.advanced(by:.seconds(5))
    while !(await predicate()) { guard ContinuousClock.now < end else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(2)) }
}
// Owned finite subprocess client. No unbounded pipe capture or sleeping process
// survives the enclosing structured scope. curl's trust check uses synthetic PEMs.
@concurrent private func subscriptionClient(_ address:HTTPTransport.Address, body:Data, started:LifecycleClientFlag, peer:String = "curl", trace:LifecycleTrace) async throws -> Int32 {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("lifecycle-http-"+UUID().uuidString)
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    defer { try? FileManager.default.removeItem(at:directory) }
    let input = directory.appendingPathComponent("input"), output = directory.appendingPathComponent("output")
    try body.write(to:input); started.output.withLock { $0 = output }
    let process = Process(); process.executableURL = URL(fileURLWithPath:"/usr/bin/curl")
    var args = ["--silent","--show-error","--no-buffer","--http1.1","--max-time","8","--noproxy","*","--output",output.path,"--data-binary","@"+input.path,
        "--header","Host: localhost","--header","Accept: application/json, text/event-stream","--header","Content-Type: application/json",
        "--header","MCP-Protocol-Version: 2026-07-28","--header","Mcp-Method: subscriptions/listen"]
    if address.tls { args += ["--cacert",try #require(Bundle.module.url(forResource:"test-cert",withExtension:"pem",subdirectory:"Resources")).path] }
    args.append("\(address.tls ? "https" : "http")://127.0.0.1:\(address.port)/mcp")
    // Controlled TLS peer (Resources/controlled_peer.py, byte-identical to the
    // reviewed CPW03-D5 operator source): loopback only, verified synthetic CA,
    // keeps TCP open after the server CloseNotify until the server closes it.
    let peerLog = directory.appendingPathComponent("peer.log")
    if peer != "curl" {
        let environment = ProcessInfo.processInfo.environment
        let executable = environment["CPW03_D5_PYTHON"] ?? "/usr/bin/python3"
        let script = try environment["CPW03_D5_PEER"]
            ?? #require(Bundle.module.url(forResource:"controlled_peer",withExtension:"py",subdirectory:"Resources")).path
        let cert = try #require(Bundle.module.url(forResource:"test-cert",withExtension:"pem",subdirectory:"Resources"))
        process.executableURL = URL(fileURLWithPath:executable)
        args = ["-B",script,"--port",String(address.port),"--ca",cert.path,"--input",input.path,"--output",output.path,"--trace",peerLog.path,"--mode",peer,"--id",trace.invocation]
    }
    defer {
        if peer != "curl", let data = try? Data(contentsOf:peerLog), data.count <= 16_384 {
            // Fixed token-only receipts written by the diagnostic peer. No HTTP body.
            print(String(decoding:data,as:UTF8.self),terminator:"")
        }
    }
    process.arguments = args; process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
    let cancelled = Mutex(false)
    try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (c:CheckedContinuation<Void,any Error>) in
            process.terminationHandler = { _ in c.resume() }
            do { try process.run(); started.value.withLock { $0 = true }; if cancelled.withLock({ $0 }) { process.terminate() } }
            catch { c.resume(throwing:error) }
        }
    } onCancel: { cancelled.withLock { $0 = true }; if process.isRunning { process.terminate() } }
    return process.terminationStatus
}

@Suite(.serialized) struct NativeLifecycleHTTP {
    @Test(arguments:[false,true]) func boundReadinessClosesAcceptedSubscriptionChannelsAndListener(tls:Bool) async throws {
        try await runLifecycle(tls:tls,peer:"curl")
    }
    // CPW03-D6 regression: the peer answers the server CloseNotify immediately but
    // leaves TCP open. The SDK-initiated close must complete within the service
    // drain budget instead of waiting for NIOSSL's 5 s shutdown timeout.
    @Test func tlsCooperativePeerHoldingTCPOpenClosesWithinDrainBudget() async throws {
        try await runLifecycle(tls:true,peer:"cooperate")
    }
    #if CPW03_D5_TLS_DIAGNOSTIC
    @Test func d5ControlledTLSCooperativePeer() async throws {
        try await runLifecycle(tls:true,peer:"cooperate")
    }
    // Intentionally noncooperative peer is a causal control, not a regression
    // admission. Keep the actual service error red, without expected-issue masking.
    @Test func d5ControlledTLSWithholdingPeer() async throws {
        try await runLifecycle(tls:true,peer:"withhold")
    }
    #endif
    private func runLifecycle(tls:Bool,peer:String) async throws {
        let trace = LifecycleTrace()
        defer { trace.dump(tls:tls) }
        #if CPW03_D5_TLS_DIAGNOSTIC
        print("D5_INVOCATION id=\(trace.invocation) tls=\(tls) peer=\(peer)")
        let registry = D5RegistryProbe(trace)
        #endif
        let core = try await Server.make(info:JSONParser().parseWithReport(Array(#"{"name":"owned-http","version":"1"}"#.utf8)).result,catalog:ServerCatalog(),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("k"),material:Data(repeating:4,count:32))],active:ScalarText("k"),clock:{1000}))
        let principal = VerifiedPrincipal(subject:ScalarText("local"),issuer:ScalarText("test"),resource:ScalarText("loopback"),scopes:[])
        let security:HTTPTransport.Security
        if tls {
            let cert = try #require(Bundle.module.url(forResource:"test-cert",withExtension:"pem",subdirectory:"Resources")), key = try #require(Bundle.module.url(forResource:"test-key",withExtension:"pem",subdirectory:"Resources"))
            security = .protectedResource(LifecycleAccess(principal:principal),try HTTPServerTLSIdentity(pemCertificateChain:Data(contentsOf:cert),pemPrivateKey:Data(contentsOf:key)))
        } else { security = .loopbackDevelopment(principal) }
        let observationInstalled = Mutex(false), observer = LifecycleChannelTrace(trace)
        #if CPW03_D5_TLS_DIAGNOSTIC
        let trackerFactory:@Sendable (Int) -> HTTPChannelTracker = { limit in
            HTTPChannelTracker(limit:limit,afterInsert:{ registry.accepted($0) },
                phaseObserver:{ phase,count in trace.mark("http.\(phase) active=\(count.map(String.init) ?? "n/a")") })
        }
        #elseif DEBUG
        let trackerFactory:@Sendable (Int) -> HTTPChannelTracker = { limit in
            HTTPChannelTracker(limit:limit,phaseObserver:{ phase,count in trace.mark("http.\(phase) active=\(count.map(String.init) ?? "n/a")") })
        }
        #else
        let trackerFactory:@Sendable (Int) -> HTTPChannelTracker = { HTTPChannelTracker(limit:$0) }
        #endif
        let transport = try HTTPTransport(server:core,configuration:.init(admission:HTTPAdmission(),authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ channel in
            trace.mark("listener.bound")
            channel.closeFuture.whenComplete { result in trace.mark("listener.closeFuture=\(result)") }
            channel.pipeline.addHandler(observer,position:.first).whenComplete { result in
                if case .success = result { observationInstalled.withLock { $0 = true }; trace.mark("child.observer.installed") }
                else { trace.mark("child.observer.installFailed=\(result)") }
            }
        },makeChannelTracker:trackerFactory)
        let address = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let component = try TransportService(name:"http",run:{ ready in
            defer { address.continuation.finish() }
            trace.mark("transport.run.enter")
            do {
                try await withTaskCancellationHandler {
                    try await transport.run { value in
                        trace.mark("transport.ready.enter"); try await ready(); address.continuation.yield(value)
                        trace.mark("transport.ready.return")
                    }
                } onCancel: { trace.mark("transport.owner.cancelled") }
                trace.mark("transport.run.joined")
            } catch { trace.mark("transport.run.error=\(error)"); throw error }
        },shutdown:{ trace.mark("transport.shutdown.enter"); await transport.shutdown(); trace.mark("transport.shutdown.return") },forceClose:{ trace.mark("component.forceClose") })
        let service = try ServerService(components:[component],policy:DrainCoordinator(drainMilliseconds:2000),stopAdmission:{
            trace.mark("stopAdmission.enter"); await core.stopAdmission(); await core.closeSubscriptions(); trace.mark("stopAdmission.return")
        })
        let bytes = Data(#"{"jsonrpc":"2.0","id":1,"method":"subscriptions/listen","params":{"notifications":{"toolsListChanged":true},"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}}"#.utf8)
        let clientStarted = LifecycleClientFlag(), clientStatus = Mutex<Int32?>(nil), bound = Mutex<HTTPTransport.Address?>(nil)
        let shutdownStarted = Mutex<ContinuousClock.Instant?>(nil)
        do { try await withThrowingTaskGroup(of:Void.self) { group in
            defer { service.requestShutdown(); group.cancelAll() }
            group.addTask {
                trace.mark("service.run.enter")
                do { try await service.run(); trace.mark("service.run.joined") }
                catch { trace.mark("service.run.error=\(error)"); throw error }
            }
            var iterator = address.stream.makeAsyncIterator()
            let value = try #require(await iterator.next()); bound.withLock { $0 = value }
            try await lifecycleWait { await service.readiness.state == .ready }
            try await lifecycleWait { observationInstalled.withLock { $0 } }
            #expect(await service.readiness.state == .ready)
            group.addTask {
                clientStatus.withLock { $0 = nil }; trace.mark("subscription.client.enter")
                do {
                    let result = try await subscriptionClient(value,body:bytes,started:clientStarted,peer:peer,trace:trace)
                    clientStatus.withLock { $0 = result }; trace.mark("subscription.client.exit=\(result)")
                } catch { trace.mark("subscription.client.error=\(error)"); throw error }
            }
            try await lifecycleWait { clientStarted.sawAcknowledgement() }
            trace.mark("subscription.acknowledged")
            #if CPW03_D5_TLS_DIAGNOSTIC
            try #require(registry.installed.withLock { $0 })
            #expect(registry.count.withLock { $0 } == 1)
            #endif
            #expect(await core.activity.subscriptions == 1)
            #expect(clientStarted.value.withLock { $0 })
            #expect(await transport.activity.connections >= 1)
            shutdownStarted.withLock { $0 = .now }; trace.mark("service.shutdown.requested")
            service.requestShutdown(); service.requestShutdown(); try await group.waitForAll()
            trace.mark("service.and.client.joined")
        } } catch {
            let report = await service.report, io = await transport.activity, activity = await core.activity
            let elapsed = shutdownStarted.withLock { $0 }.map { $0.duration(to:.now).description } ?? "not-started"
            print("LIFECYCLE_FAILURE_DIAGNOSTIC tls=\(tls) error=\(error) elapsed=\(elapsed) started=\(report.started) joined=\(report.joined) escalated=\(report.escalated) failure=\(String(describing:report.failure)) connections=\(io.connections) requests=\(io.requests) coreActive=\(activity.active) subscriptions=\(activity.subscriptions)")
            throw error
        }
        #expect(clientStatus.withLock { $0 } == 0)
        let report = await service.report, activity = await core.activity, io = await transport.activity
        #expect(report.joined == 1 && report.escalated == 0 && report.failure == nil)
        #expect(activity.active == 0 && activity.subscriptions == 0 && activity.eventBytes == 0 && activity.bufferedBytes == 0)
        #expect(io.connections == 0 && io.requests == 0)
        let value = try #require(bound.withLock { $0 })
        #if canImport(Darwin)
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        defer { _ = Darwin.close(fd) }
        #elseif canImport(Glibc)
        let fd = Glibc.socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        defer { _ = Glibc.close(fd) }
        #endif
        var target = sockaddr_in()
        #if canImport(Darwin)
        target.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        #endif
        target.sin_family = sa_family_t(AF_INET); target.sin_port = UInt16(value.port).bigEndian; target.sin_addr.s_addr = inet_addr("127.0.0.1")
        #if canImport(Darwin)
        let status = withUnsafePointer(to:&target) { p in p.withMemoryRebound(to:sockaddr.self,capacity:1) { Darwin.connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        #elseif canImport(Glibc)
        let status = withUnsafePointer(to:&target) { p in p.withMemoryRebound(to:sockaddr.self,capacity:1) { Glibc.connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        #endif
        #expect(status == -1 && errno == ECONNREFUSED)
    }
    @Test func embeddedCancellationJoinsListenerAndCooperativeActiveProvider() async throws {
        let entered = Mutex(false), cancelled = Mutex(false)
        let tool = ToolRegistration(definition:try JSONParser().parseWithReport(Array(#"{"name":"slow","inputSchema":{"type":"object"}}"#.utf8)).result) { _,_ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(30)) } catch { cancelled.withLock { $0 = true }; throw error }
            throw CoreFailure.invalidOutput
        }
        let core = try await Server.make(info:JSONParser().parseWithReport(Array(#"{"name":"cancel-http","version":"1"}"#.utf8)).result,catalog:ServerCatalog(tools:[tool]),cursors:CursorProtector(keys:[.init(identifier:ScalarText("k"),material:Data(repeating:4,count:32))],active:ScalarText("k"),clock:{1000}))
        let transport = try HTTPTransport(server:core,configuration:.init(admission:HTTPAdmission(),authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(.init(subject:ScalarText("local"),issuer:ScalarText("host"),resource:ScalarText("loopback"),scopes:[])),drainMilliseconds:50))
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let component = try TransportService(name:"http",run:{ mark in defer { ready.continuation.finish() }; try await transport.run { value in try await mark(); ready.continuation.yield(value) } },shutdown:{ await transport.shutdown() })
        let service = try ServerService(server:core,components:[component],policy:DrainCoordinator(drainMilliseconds:100))
        try await withThrowingTaskGroup(of:Void.self) { group in
            defer { service.requestShutdown(); group.cancelAll() }
            group.addTask { await #expect(throws:CancellationError.self) { try await service.run() } }
            var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
            let process = Process(); process.executableURL = URL(fileURLWithPath:"/usr/bin/curl"); process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
            process.arguments = ["--silent","--max-time","8","--noproxy","*","--header","Host: localhost","--header","Content-Type: application/json","--header","Accept: application/json, text/event-stream","--header","MCP-Protocol-Version: 2026-07-28","--header","Mcp-Method: tools/call","--header","Mcp-Name: slow","--data-binary",#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"slow","_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}}"#,"http://127.0.0.1:\(address.port)/mcp"]
            // Termination is independently finite; it is joined before this scope exits.
            group.addTask {
                await withCheckedContinuation { (c:CheckedContinuation<Void,Never>) in process.terminationHandler = { _ in c.resume() }; do { try process.run() } catch { c.resume() } }
            }
            try await lifecycleWait { entered.withLock { $0 } }; group.cancelAll(); try await group.waitForAll()
        }
        #expect(cancelled.withLock { $0 })
        #expect(await service.report.joined == 1); #expect(await service.readiness.state == .stopped)
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.bufferedBytes == 0)
    }
}
