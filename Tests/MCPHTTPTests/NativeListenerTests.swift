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
import NIOCore
import NIOPosix
import Logging
import MCPProtocol
import MCPServer
import MCPTasks
@testable import MCPHTTP
import MCPHTTPAuthorization
#if os(macOS) || os(iOS)
import NIOTransportServices
#endif

private func parseHTTP(_ text:String) throws -> JSON { try JSONParser().parseWithReport(Array(text.utf8)).result }
private func httpResource(_ name:String) throws -> URL {
    try #require(Bundle.module.url(forResource:name,withExtension:"pem",subdirectory:"Resources"))
}
private let anonymousHTTP = VerifiedPrincipal(subject:ScalarText("anonymous"),issuer:ScalarText("development"),resource:ScalarText("loopback"),scopes:[])
private func httpCore(tools:[ToolRegistration] = [], events:EventPolicy? = nil, configuration:ServerConfiguration? = nil) async throws -> Server {
    try await Server.make(info:parseHTTP(#"{"name":"http-test","version":"1"}"#),catalog:ServerCatalog(tools:tools),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("http"),material:Data(repeating:5,count:32))],active:ScalarText("http"),clock:{1000}),configuration:configuration,events:events)
}
private func rpcHTTP(method:String = "tools/list", id:Int = 1, params:String = "") -> Data {
    Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"\(method)\",\"params\":{\(params)\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{}}}}".utf8)
}
private func withHTTP(_ server:Server,security:HTTPTransport.Security = .loopbackDevelopment(anonymousHTTP),
    mode:HTTPTransport.ResponseMode = .json, io:Int64 = 5000,drain:Int64 = 100,
    maximumBody:Int = 1_048_576,connections:Int = 8,
    makeEventLoops:(@Sendable () -> HTTPEventLoopOwner)? = nil,
    observeBoundChannel:@escaping @Sendable (any NIOCore.Channel) -> Void = { _ in },
    makeChannelTracker:(@Sendable (Int) -> HTTPChannelTracker)? = nil,
    observeBodyWrite:HTTPBodyWriteObserver? = nil,
    writeTrace:HTTPWriteTrace? = nil,
    body:@escaping @Sendable (HTTPTransport.Address,HTTPTransport) async throws -> Void) async throws {
    let configuration = try HTTPTransport.Configuration(
        admission:HTTPAdmission(maximumBodyBytes:maximumBody),authority:AuthorityPolicy(authorities:["localhost"],origins:["https://allowed.example"]),
        security:security,responseMode:mode,connections:connections,ioMilliseconds:io,drainMilliseconds:drain)
    let transport: HTTPTransport
    if makeEventLoops != nil || makeChannelTracker != nil || observeBodyWrite != nil || writeTrace != nil {
        transport = try HTTPTransport(server:server,configuration:configuration,
            makeEventLoops:makeEventLoops ?? { HTTPEventLoopOwner() },observeBoundChannel:observeBoundChannel,
            makeChannelTracker:makeChannelTracker ?? { HTTPChannelTracker(limit:$0) },observeBodyWrite:observeBodyWrite,writeTrace:writeTrace)
    } else { transport = try HTTPTransport(server:server,configuration:configuration) }
    let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
    async let run:Void = runHTTP(transport,ready:ready.continuation)
    var iterator = ready.stream.makeAsyncIterator()
    guard let address = await iterator.next() else { try await run; throw CoreFailure.disconnected }
    try await body(address,transport)
    await transport.shutdown()
    try await run
    let activity = await server.activity
    #expect(activity.active == 0 && activity.queued == 0 && activity.requests == 0 && activity.bufferedBytes == 0 && activity.subscriptions == 0)
}
private func runHTTP(_ transport:HTTPTransport,ready:AsyncStream<HTTPTransport.Address>.Continuation) async throws {
    defer { ready.finish() }
    do { try await transport.run { address in ready.yield(address) } }
    catch is CancellationError { }
}
private struct CurlResult:Sendable { let exit:Int32,status:Int,headers:String,body:Data,stderr:String }
@concurrent private func curlHTTP(_ address:HTTPTransport.Address,data:Data? = nil,method:String = "POST",path:String = "/mcp",
    headers:[String] = [], trust:Bool = true) async throws -> CurlResult {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("mcp-http-test-"+UUID().uuidString)
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    defer { try? FileManager.default.removeItem(at:directory) }
    let out = directory.appendingPathComponent("body"), head = directory.appendingPathComponent("headers")
    let process = Process(), stdout = Pipe(), stderr = Pipe()
    process.executableURL = URL(fileURLWithPath:"/usr/bin/curl")
    var arguments = ["-sS","--http1.1","--max-time","5","--noproxy","*","-X",method,
        "-D",head.path,"-o",out.path,"-w","%{http_code}","-H","Host: localhost",
        "-H","Accept: application/json, text/event-stream","-H","Content-Type: application/json",
        "-H","MCP-Protocol-Version: 2026-07-28","-H","Mcp-Method: tools/list"]
    // curl appends ordinary repeated -H fields. Replace the defaults here;
    // raw-socket cases below exercise actual duplicate-header rejection.
    let overridden = Set(headers.map { $0.split(separator:":",maxSplits:1,omittingEmptySubsequences:false)[0].lowercased() })
    var filtered:[String] = []
    var i = 0
    while i < arguments.count {
        if arguments[i] == "-H", overridden.contains(arguments[i+1].split(separator:":",maxSplits:1)[0].lowercased()) { i += 2; continue }
        filtered.append(arguments[i]); i += 1
    }
    arguments = filtered
    for header in headers { arguments += ["-H",header] }
    if address.tls && trust { arguments += ["--cacert",try httpResource("test-cert").path] }
    if let data {
        let input = directory.appendingPathComponent("input"); try data.write(to:input)
        arguments += ["--data-binary","@"+input.path]
    }
    arguments.append("\(address.tls ? "https" : "http")://127.0.0.1:\(address.port)\(path)")
    process.arguments = arguments; process.standardOutput = stdout; process.standardError = stderr
    try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Void, any Error>) in
        process.terminationHandler = { _ in continuation.resume() }
        do { try process.run() } catch { continuation.resume(throwing:error) }
    }
    let diagnostics = String(decoding:stderr.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
    if process.terminationStatus != 0 { print("CURL_FAILURE status=\(process.terminationStatus) \(diagnostics)") }
    let status = Int(String(decoding:stdout.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)) ?? 0
    return .init(exit:process.terminationStatus,status:status,headers:(try? String(contentsOf:head,encoding:.utf8)) ?? "",
        body:(try? Data(contentsOf:out)) ?? Data(),stderr:diagnostics)
}
private final class HTTPStreamingCurl: @unchecked Sendable {
    private struct Output { var bytes = Data(); var ended = false }
    private let output = Mutex(Output())
    private let process = Process()
    private let stderr = Pipe()
    init(_ address:HTTPTransport.Address, body:Data, token:String) throws {
        precondition(address.tls)
        let stdout = Pipe()
        #if os(Linux)
        // Foundation Process can inherit a blocked SIGTERM from a Swift worker.
        // Reset only the test child's SIGTERM disposition and mask before exec.
        process.executableURL = URL(fileURLWithPath:"/usr/bin/env")
        let commandPrefix = ["--default-signal=TERM","/usr/bin/curl"]
        #else
        process.executableURL = URL(fileURLWithPath:"/usr/bin/curl")
        let commandPrefix: [String] = []
        #endif
        process.arguments = commandPrefix + ["-sS","--http1.1","--no-buffer","--include","--max-time","30","--noproxy","*",
            "--cacert",try httpResource("test-cert").path,"-X","POST",
            "-H","Host: localhost","-H","Accept: application/json, text/event-stream","-H","Content-Type: application/json",
            "-H","MCP-Protocol-Version: 2026-07-28","-H","Mcp-Method: subscriptions/listen",
            "-H","Authorization: Bearer \(token)","--data-binary",String(decoding:body,as:UTF8.self),
            "https://127.0.0.1:\(address.port)/mcp"]
        process.standardOutput = stdout; process.standardError = stderr
        #if os(Linux)
        // Query the actual launching thread; a nil set does not modify its mask.
        var launchMask = sigset_t()
        let maskResult = pthread_sigmask(SIG_SETMASK, nil, &launchMask)
        let launchTermBlocked = maskResult == 0 ? sigismember(&launchMask, SIGTERM) : -1
        #endif
        try process.run()
        #if os(Linux)
        print("HTTPS_STREAM_LAUNCH pid=\(process.processIdentifier) launchThreadSIGTERMBlocked=\(launchTermBlocked) maskQuery=\(maskResult)")
        #endif
        let reader = stdout.fileHandleForReading
        let thread = Thread { [self] in
            while true {
                let bytes = reader.availableData
                if bytes.isEmpty { output.withLock { $0.ended = true }; return }
                output.withLock { $0.bytes.append(bytes) }
            }
        }
        thread.name = "MCP HTTPS streaming test reader"; thread.start()
    }
    var text:String { output.withLock { String(decoding:$0.bytes,as:UTF8.self) } }
    func frames() throws -> [JSONObject] {
        let normalized = text.replacingOccurrences(of:"\r\n",with:"\n")
        let dataLines = normalized.components(separatedBy:"\n").filter { $0.hasPrefix("data: ") }
        return try dataLines.map { line in
            let json = try JSONParser().parseWithReport(Array(line.dropFirst(6).utf8)).result
            return try #require(json.objectValue)
        }
    }
    var ended:Bool { output.withLock { $0.ended } }
    var processRunning:Bool { process.isRunning }
    var finished:Bool { ended && !process.isRunning }
    // Read only selected kernel state of this test's own child. Never emit its
    // arguments, environment, request content or bearer token.
    func observeStopSignal(_ phase:String) {
        #if os(Linux)
        let pid = process.processIdentifier
        guard process.isRunning,
              let status = try? String(contentsOfFile:"/proc/\(pid)/status",encoding:.utf8) else {
            print("HTTPS_STREAM_SIGNAL phase=\(phase) pid=\(pid) childRunning=\(process.isRunning) procStatus=unavailable")
            return
        }
        let allowed:Set<String> = ["Name","State","PPid","Threads","SigBlk","SigPnd","ShdPnd","SigIgn","SigCgt"]
        var fields:[String:String] = [:]
        for line in status.split(separator:"\n") {
            let pair = line.split(separator:":",maxSplits:1)
            if pair.count == 2, allowed.contains(String(pair[0])) {
                fields[String(pair[0])] = pair[1].trimmingCharacters(in:.whitespaces)
            }
        }
        guard fields["PPid"] == String(getpid()), fields["Name"] == "curl" else {
            print("HTTPS_STREAM_SIGNAL phase=\(phase) pid=\(pid) procStatus=notOwnedCurl")
            return
        }
        let observed = fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator:" ")
        print("HTTPS_STREAM_SIGNAL phase=\(phase) pid=\(pid) childRunning=\(process.isRunning) \(observed)")
        #endif
    }
    func stop() { if process.isRunning { process.terminate() } }
    var terminationReason:Process.TerminationReason { process.terminationReason }
    var exit:Int32 { process.terminationStatus }
}

private func codeHTTP(_ result:CurlResult) throws -> Int? {
    try JSONParser().parseWithReport(Array(result.body)).result.objectValue?["error"]?.objectValue?["code"]?.numberValue?.integer(as:Int.self,limits:.balanced)
}







private final class HTTPLogCapture: Sendable {
    struct Entry: Sendable { let level:Logger.Level, message:String }
    let entries = Mutex<[Entry]>([])
}
private struct HTTPLogHandler: LogHandler {
    let capture:HTTPLogCapture
    var metadata:Logger.Metadata = [:]
    var logLevel:Logger.Level = .debug
    subscript(metadataKey key:String) -> Logger.Metadata.Value? { get { metadata[key] } set { metadata[key] = newValue } }
    func log(event:LogEvent) { capture.entries.withLock { $0.append(.init(level:event.level,message:event.message.description)) } }
}

// Observes actual child channels without changing the production transport.
private final class HTTPAcceptedChannelProbe: ChannelInboundHandler, Sendable {
    typealias InboundIn = any NIOCore.Channel
    struct State { var channels:[any NIOCore.Channel] = []; var completed = 0; var failures = 0 }
    let state = Mutex(State())
    func channelRead(context:ChannelHandlerContext,data:NIOAny) {
        let channel = unwrapInboundIn(data)
        state.withLock { $0.channels.append(channel) }
        channel.closeFuture.whenComplete { [self] result in
            state.withLock { state in
                state.completed += 1
                if case .failure = result { state.failures += 1 }
            }
        }
        context.fireChannelRead(data)
    }
}

private final class HTTPCallCounter:Sendable {
    private let value = Mutex(0)
    func increment() { value.withLock { $0 += 1 } }
    var count:Int { value.withLock { $0 } }
}
private struct HTTPVerifier:TokenVerifier {
    let calls:HTTPCallCounter
    func verify(_ bearerToken:String,forResource resource:ScalarText) async throws -> VerifiedAccessToken {
        calls.increment()
        if bearerToken == "fail" { throw HTTPAdmission.Failure.malformed }
        let issuer = ScalarText(bearerToken == "issuer" ? "https://wrong.example" : "https://issuer.example")
        let actual = bearerToken == "audience" ? ScalarText("https://other.example/mcp") : resource
        let scopes:Set<ScalarText> = bearerToken == "scope" ? [] : [ScalarText("read")]
        return .init(principal:.init(subject:ScalarText(bearerToken == "second" ? "second" : "first"),issuer:issuer,resource:actual,scopes:scopes),
            expiresAtUnixSeconds:bearerToken == "expired" ? 100 : 200)
    }
}
private func httpSecurity(_ calls:HTTPCallCounter = HTTPCallCounter(),verifier:(any TokenVerifier)? = nil) async throws -> HTTPTransport.Security {
    let metadata = try await ProtectedResourceMetadata(resource:ScalarText("https://localhost/mcp"),authorizationServers:["https://issuer.example"],scopes:["read"])
    let middleware = try AuthorizationMiddleware(verifier:verifier ?? HTTPVerifier(calls:calls),resource:metadata.resource,issuers:[ScalarText("https://issuer.example")],
        policy:ScopePolicy(baseline:[ScalarText("read")]),now:{100})
    let cert = try Data(contentsOf:httpResource("test-cert"))
    let key = try Data(contentsOf:httpResource("test-key"))
    return .protectedResource(try HTTPAuthorizationPolicy(middleware:middleware,metadata:metadata),try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:key))
}




private final class HTTPTestSocket:Sendable {
    private let descriptor:Mutex<Int32>
    func constrainReceiveWindow() { var size:Int32 = 1024; let fd = descriptor.withLock { $0 }; _ = setsockopt(fd,SOL_SOCKET,SO_RCVBUF,&size,socklen_t(MemoryLayout<Int32>.size)) }
    init(_ address:HTTPTransport.Address,receiveWindow:Int32? = nil) throws {
        #if canImport(Darwin)
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        #elseif canImport(Glibc)
        let fd = Glibc.socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
        #endif
        guard fd >= 0 else { throw POSIXError(.ENFILE) }
        descriptor = Mutex(fd)
        if var size = receiveWindow { _ = setsockopt(fd,SOL_SOCKET,SO_RCVBUF,&size,socklen_t(MemoryLayout<Int32>.size)) }
        var timeout = timeval(tv_sec:3,tv_usec:0)
        _ = setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
        _ = setsockopt(fd,SOL_SOCKET,SO_SNDTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
        #if canImport(Darwin)
        var one:Int32 = 1
        _ = setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&one,socklen_t(MemoryLayout<Int32>.size))
        #endif
        var target = sockaddr_in()
        #if canImport(Darwin)
        target.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        #endif
        target.sin_family = sa_family_t(AF_INET)
        target.sin_port = UInt16(address.port).bigEndian; target.sin_addr.s_addr = inet_addr("127.0.0.1")
        #if canImport(Darwin)
        let result = withUnsafePointer(to:&target) { p in p.withMemoryRebound(to:sockaddr.self,capacity:1) { Darwin.connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        #elseif canImport(Glibc)
        let result = withUnsafePointer(to:&target) { p in p.withMemoryRebound(to:sockaddr.self,capacity:1) { Glibc.connect(fd,$0,socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        #endif
        guard result == 0 else { closeSocket(); throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO) }
    }
    deinit { let fd = descriptor.withLock { $0 }; if fd >= 0 { Self.closeDescriptor(fd) } }
    func closeSocket() { let fd = descriptor.withLock { let fd = $0; $0 = -1; return fd }; if fd >= 0 { Self.closeDescriptor(fd) } }
    private static func closeDescriptor(_ fd:Int32) {
        #if canImport(Darwin)
        _ = Darwin.close(fd)
        #elseif canImport(Glibc)
        _ = Glibc.close(fd)
        #endif
    }
    func send(_ data:Data) throws {
        let fd = descriptor.withLock { $0 }
        try data.withUnsafeBytes { pointer in
            var sent = 0
            while sent < pointer.count {
                #if canImport(Darwin)
                let count = Darwin.send(fd,pointer.baseAddress!.advanced(by:sent),pointer.count-sent,0)
                #elseif canImport(Glibc)
                let count = Glibc.send(fd,pointer.baseAddress!.advanced(by:sent),pointer.count-sent,Int32(MSG_NOSIGNAL))
                #endif
                guard count > 0 else { throw POSIXError(.EIO) }; sent += count
            }
        }
    }
    @concurrent func receive(until marker:String? = nil,maximum:Int = 8_388_608) async throws -> Data {
        let fd = descriptor.withLock { $0 }
        return try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Data, any Error>) in
            let thread = Thread {
                do { continuation.resume(returning:try Self.read(fd,marker:marker,maximum:maximum)) }
                catch { continuation.resume(throwing:error) }
            }
            thread.name = "MCP native HTTP test socket"; thread.start()
        }
    }
    private static func read(_ fd:Int32,marker:String?,maximum:Int) throws -> Data {
        var collected = Data(),buffer = [UInt8](repeating:0,count:4096)
        while collected.count < maximum {
            #if canImport(Darwin)
            let count = recv(fd,&buffer,min(buffer.count,maximum-collected.count),0)
            #elseif canImport(Glibc)
            let count = Glibc.recv(fd,&buffer,min(buffer.count,maximum-collected.count),0)
            #endif
            if count == 0 { return collected }
            if count < 0 { print("SOCKET_READ_FAILURE bytes=\(collected.count) prefix=\(String(decoding:collected.prefix(1024),as:UTF8.self))"); throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO) }
            collected.append(contentsOf:buffer.prefix(count))
            if let marker, String(decoding:collected,as:UTF8.self).contains(marker) { return collected }
        }
        throw HTTPAdmission.Failure.tooLarge
    }
    func request(_ bytes:Data,method:String = "tools/list",chunked:Bool = false,close:Bool = false) throws {
        let head = "POST /mcp HTTP/1.1\r\nHost: localhost\r\nAccept: application/json, text/event-stream\r\nContent-Type: application/json\r\nMCP-Protocol-Version: 2026-07-28\r\nMcp-Method: \(method)\r\n\(method == "tools/call" ? "Mcp-Name: wait\r\n" : "")\(close ? "Connection: close\r\n" : "")\(chunked ? "Transfer-Encoding: chunked" : "Content-Length: \(bytes.count)")\r\n\r\n"
        try send(Data(head.utf8))
        if chunked {
            for start in stride(from:0,to:bytes.count,by:7) {
                let chunk = bytes[start..<min(start+7,bytes.count)]
                try send(Data("\(String(chunk.count,radix:16))\r\n".utf8)+chunk+Data("\r\n".utf8))
            }
            try send(Data("0\r\n\r\n".utf8))
        } else { try send(bytes) }
    }
}
private func waitHTTP(_ condition:@escaping @Sendable () async -> Bool,milliseconds:Int64 = 2000) async throws {
    let deadline = ContinuousClock.now.advanced(by:.milliseconds(milliseconds))
    while !(await condition()) {
        guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }
        try await Task.sleep(for:.milliseconds(2))
    }
}


#if DEBUG
/// Bounded diagnostic collector: actual accepted channel, writability change
/// and exact body write invocation. No test callback awaits, stalls or writes.
private final class H4WriteProbe: Sendable {
    struct Pending: Sendable {
        let channel: any NIOCore.Channel
        let event: HTTPBodyWriteObservation
        var sample: ContinuousClock.Instant?
        var transition: ContinuousClock.Instant?
        var candidate: Witness? = nil
    }
    struct Witness: Sendable {
        let id: UUID
        let bytes: Int
        let elapsed: Duration
        let kind: HTTPBodyWriteObservation.Kind
        let epoch: Int
        let through: ContinuousClock.Instant

        func satisfies(_ expected: HTTPBodyWriteObservation.Kind) -> Bool {
            (expected == .body || expected == .keepalive) &&
                kind == expected && bytes > 0 && epoch > 0 && elapsed >= .milliseconds(20)
        }
    }
    struct Auxiliary {
        var entered = 0
        var returned = 0
        var threw = 0
        var overlapSamples = 0
        var longestOverlap: Duration = .zero
        var description: String {
            "entered=\(entered) returned=\(returned) threw=\(threw) overlapSamples=\(overlapSamples) longestOverlap=\(longestOverlap)"
        }
    }
    struct State {
        // Retain at most eight closed/live Channel objects during this test
        // so an allocator cannot recycle a departed channel's identity.
        var accepted: [any NIOCore.Channel] = []
        var invalidReasons: [String] = []
        var nonWritableSince: [ObjectIdentifier: ContinuousClock.Instant] = [:]
        var pending: [UUID: Pending] = [:]
        var witness: Witness?
        var joinedBodyWitness: Witness?
        var joinedKeepaliveWitness: Witness?
        var readingControlReturned = false
        var senderBufferBefore: Int?
        var senderBufferAfter: Int?
        var waterMarkLow: Int?
        var waterMarkHigh: Int?
        var nonWritableTransitions = 0
        var writableTransitions = 0
        var firstBodyEntered = 0
        var firstBodyReturned = 0
        var firstBodyThrew = 0
        var keepalive = Auxiliary()
        var finish = Auxiliary()
        var samples = 0
        var overlapSamples = 0
        var longestOverlap: Duration = .zero
        var invalid: Bool { !invalidReasons.isEmpty }
        mutating func invalidate(_ reason: String) {
            if invalidReasons.count < 16 { invalidReasons.append(reason) }
        }
        func contains(_ key: ObjectIdentifier) -> Bool {
            accepted.contains { ObjectIdentifier($0) == key }
        }
        var first: ObjectIdentifier? { accepted.first.map { ObjectIdentifier($0) } }
    }
    private let state = Mutex(State())

    func accepted(_ channel: any NIOCore.Channel) {
        let ordinal = state.withLock { s -> Int? in
            guard s.accepted.count < 8, !s.contains(ObjectIdentifier(channel)) else {
                s.invalidate("duplicate or excess accepted channel"); return nil
            }
            s.accepted.append(channel)
            return s.accepted.count
        }
        guard let ordinal else { return }
        // LimitedHTTPChannel.setup invokes the tracker before the HTTP
        // pipeline is installed, on the child's event loop. Fail closed if
        // that assumption differs on an actual backend.
        guard channel.eventLoop.inEventLoop else {
            state.withLock { $0.invalidate("accepted callback outside event loop") }; return
        }
        do { try channel.pipeline.syncOperations.addHandler(H4WritabilityObserver(probe:self)) }
        catch { state.withLock { $0.invalidate("observer installation failed") }; return }
        #if os(Linux)
        // The old fixture constrained only the peer's receive window. Bound
        // the actual first accepted TCP socket's send buffer and NIO's queue
        // watermarks as well. This changes test stimulus, never isWritable,
        // a promise, a write result or the transport's production defaults.
        // Leave the later reading-control connection at its normal settings.
        if ordinal == 1 {
            guard let options = channel.syncOptions else {
                state.withLock { $0.invalidate("missing synchronous POSIX options") }; return
            }
            do {
                let option = ChannelOptions.socketOption(.so_sndbuf)
                let before = try options.getOption(option)
                try options.setOption(option, value: 16_384)
                try options.setOption(ChannelOptions.writeBufferWaterMark, value: .init(low: 8_192, high: 16_384))
                let after = try options.getOption(option)
                let mark = try options.getOption(ChannelOptions.writeBufferWaterMark)
                state.withLock { s in
                    s.senderBufferBefore = Int(before)
                    s.senderBufferAfter = Int(after)
                    s.waterMarkLow = mark.low
                    s.waterMarkHigh = mark.high
                    // Linux may report the doubled SO_SNDBUF value. Require
                    // actual bounded settings, not exact kernel accounting.
                    if after <= 0 || after > 65_536 || mark.low != 8_192 || mark.high != 16_384 {
                        s.invalidate("unexpected POSIX pressure option readback")
                    }
                }
            } catch {
                state.withLock { $0.invalidate("POSIX pressure option setup failed: \(error)") }
            }
        }
        #endif
    }

    func writability(_ channel: any NIOCore.Channel) {
        state.withLock { s in
            let key = ObjectIdentifier(channel)
            guard s.contains(key) else { s.invalidate("unknown writability channel"); return }
            if channel.isWritable {
                if s.nonWritableSince.removeValue(forKey:key) != nil && key == s.first { s.writableTransitions += 1 }
            } else if s.nonWritableSince[key] == nil {
                s.nonWritableSince[key] = .now
                if key == s.first { s.nonWritableTransitions += 1 }
            }
        }
    }

    func write(_ channel: any NIOCore.Channel, _ event: HTTPBodyWriteObservation) {
        // Track the actual auxiliary invocations separately. Neither can
        // satisfy the original positive-byte MCP data-body witness.
        guard event.kind == .body || event.kind == .keepalive || event.kind == .finish else { return }
        state.withLock { s in
            let key = ObjectIdentifier(channel)
            guard s.contains(key) else { s.invalidate("unknown writer channel"); return }
            switch event.phase {
            case .entered:
                guard s.pending.count < 8, s.pending[event.id] == nil else {
                    s.invalidate("duplicate or excess pending body write"); return
                }
                s.pending[event.id] = .init(channel:channel,event:event,sample:nil,transition:nil)
                if key == s.first {
                    switch event.kind {
                    case .body: s.firstBodyEntered += 1
                    case .keepalive: s.keepalive.entered += 1
                    case .finish: s.finish.entered += 1
                    default: break
                    }
                }
            case .returned, .threw:
                guard let pending = s.pending.removeValue(forKey:event.id),
                      ObjectIdentifier(pending.channel) == key,
                      pending.event.kind == event.kind, pending.event.bytes == event.bytes, event.at >= pending.event.at else {
                    s.invalidate("unmatched body write completion"); return
                }
                if key == s.first {
                    // A sampled interval is not a terminal witness until the
                    // same invocation throws. A delayed observer callback
                    // must not turn a post-return sample into evidence.
                    if event.phase == .threw, let candidate = pending.candidate,
                       candidate.id == event.id, candidate.kind == event.kind,
                       candidate.bytes == event.bytes, event.at >= candidate.through,
                       candidate.satisfies(event.kind) {
                        if event.kind == .body, s.joinedBodyWitness == nil {
                            s.joinedBodyWitness = candidate
                        } else if event.kind == .keepalive, s.joinedKeepaliveWitness == nil {
                            s.joinedKeepaliveWitness = candidate
                        }
                    }
                    let returned = event.phase == .returned
                    switch event.kind {
                    case .body:
                        if returned { s.firstBodyReturned += 1 } else { s.firstBodyThrew += 1 }
                    case .keepalive:
                        if returned { s.keepalive.returned += 1 } else { s.keepalive.threw += 1 }
                    case .finish:
                        if returned { s.finish.returned += 1 } else { s.finish.threw += 1 }
                    default: break
                    }
                } else if event.kind == .body && event.phase == .returned && event.bytes > 0 {
                    s.readingControlReturned = true
                }
            }
        }
    }

    /// Two observations on one invocation and uninterrupted non-writable
    /// epoch. The test deliberately does not read the peer during sampling.
    func sample() {
        state.withLock { s in
            guard let first = s.first, !s.invalid else { return }
            let now = ContinuousClock.now
            s.samples += 1
            for id in Array(s.pending.keys) {
                guard var pending = s.pending[id], ObjectIdentifier(pending.channel) == first else { continue }
                if pending.channel.isActive, !pending.channel.isWritable,
                   let transition = s.nonWritableSince[first],
                   (pending.event.bytes > 0 || pending.event.kind == .finish),
                   now >= pending.event.at, now >= transition {
                    let elapsed: Duration
                    if pending.transition == transition, let earlier = pending.sample {
                        elapsed = earlier.duration(to:now)
                    } else {
                        pending.transition = transition; pending.sample = now
                        elapsed = .zero
                    }
                    if pending.candidate == nil, elapsed >= .milliseconds(20),
                       pending.event.bytes > 0,
                       pending.event.kind == .body || pending.event.kind == .keepalive {
                        let candidate = Witness(id:id,bytes:pending.event.bytes,elapsed:elapsed,
                            kind:pending.event.kind,epoch:s.nonWritableTransitions,through:now)
                        if candidate.satisfies(pending.event.kind) {
                            pending.candidate = candidate
                        }
                    }
                    switch pending.event.kind {
                    case .body:
                        s.overlapSamples += 1
                        s.longestOverlap = max(s.longestOverlap,elapsed)
                        // Retain the previous non-Linux diagnostic contract.
                        if s.witness == nil, let candidate = pending.candidate { s.witness = candidate }
                    case .keepalive:
                        s.keepalive.overlapSamples += 1
                        s.keepalive.longestOverlap = max(s.keepalive.longestOverlap,elapsed)
                    case .finish:
                        s.finish.overlapSamples += 1
                        s.finish.longestOverlap = max(s.finish.longestOverlap,elapsed)
                    default: break
                    }
                } else { pending.transition = nil; pending.sample = nil }
                s.pending[id] = pending
            }
        }
    }
    var witness: Witness? { state.withLock { $0.invalid ? nil : $0.witness } }
    func joinedWitness(for kind: HTTPBodyWriteObservation.Kind) -> Witness? {
        state.withLock { s in
            guard !s.invalid, s.pending.isEmpty else { return nil }
            let candidate: Witness?
            switch kind {
            case .body: candidate = s.joinedBodyWitness
            case .keepalive: candidate = s.joinedKeepaliveWitness
            default: return nil
            }
            guard let candidate, candidate.satisfies(kind) else { return nil }
            return candidate
        }
    }
    var exactReadingRecovery: Bool {
        state.withLock { !$0.invalid && $0.accepted.count == 2 && $0.pending.isEmpty && $0.readingControlReturned }
    }
    // Break the diagnostic-only strong retention even if the native witness
    // fails; closed channel/pipeline lifetimes are not a test-owned cache.
    func releaseChannels() {
        state.withLock { s in s.accepted.removeAll(); s.pending.removeAll(); s.nonWritableSince.removeAll() }
    }
    var diagnostics: String {
        state.withLock { s in
            "accepted=\(s.accepted.count) pending=\(s.pending.count) readingControl=\(s.readingControlReturned) invalid=\(s.invalidReasons)" +
                " sndbufBefore=\(s.senderBufferBefore ?? -1) sndbufAfter=\(s.senderBufferAfter ?? -1)" +
                " low=\(s.waterMarkLow ?? -1) high=\(s.waterMarkHigh ?? -1)" +
                " nonWritable=\(s.nonWritableTransitions) writableAgain=\(s.writableTransitions)" +
                " entered=\(s.firstBodyEntered) returned=\(s.firstBodyReturned) threw=\(s.firstBodyThrew)" +
                " samples=\(s.samples) overlapSamples=\(s.overlapSamples) longestOverlap=\(s.longestOverlap)"
        }
    }
    var auxiliaryDiagnostics: String {
        state.withLock { s in
            "keepalive(\(s.keepalive.description)) finish(\(s.finish.description))"
        }
    }
    var cleanAndReadingControl: Bool {
        state.withLock { !$0.invalid && $0.pending.isEmpty && $0.readingControlReturned }
    }
}

private final class H4WritabilityObserver: ChannelInboundHandler, Sendable {
    typealias InboundIn = NIOAny
    let probe: H4WriteProbe
    init(probe:H4WriteProbe) { self.probe = probe }
    func channelWritabilityChanged(context:ChannelHandlerContext) {
        probe.writability(context.channel)
        context.fireChannelWritabilityChanged()
    }
    func channelRead(context:ChannelHandlerContext,data:NIOAny) { context.fireChannelRead(data) }
}
#endif

private enum StalledHTTPProviderLifetime: String, Sendable, Equatable {
    case finite, untilCancellation
}

private struct StalledWriterObservation: Sendable {
    let tracker: @Sendable (Int) -> HTTPChannelTracker
    let writer: HTTPBodyWriteObserver
    let sample: @Sendable () -> Void
    let afterStall: @Sendable () -> Void
    let afterRecovery: @Sendable () -> Void
}

private func exerciseStalledHTTPWriter(_ lifetime: StalledHTTPProviderLifetime, observation: StalledWriterObservation? = nil,
                                       eventBytes: Int = 80_000) async throws {
    // Separate diagnostic stimulus, with the original 32-event upper bound.
    precondition(eventBytes == 80_000 || eventBytes == 16_000)
    let entered = HTTPCallCounter(),returned = HTTPCallCounter(),cancelled = HTTPCallCounter()
    let disconnected = HTTPCallCounter(),unexpected = HTTPCallCounter()
    let attempted = HTTPCallCounter(),admitted = HTTPCallCounter(),filtered = HTTPCallCounter()
    let release = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
    defer { release.continuation.finish() }
    let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,context in
        entered.increment()
        do {
            do {
                // Finite events exercise socket backpressure without a terminal
                // result large enough to test the independent terminal-work cap.
                for _ in 1...32 {
                    attempted.increment()
                    if try await context.log(.debug,data:.string(String(repeating:"x",count:eventBytes))) { admitted.increment() }
                    else { filtered.increment() }
                    try await Task.sleep(for:.milliseconds(2))
                }
            } catch {
                if lifetime == .finite { throw error }
                // Logging is optional for this deliberately still-live provider.
                // A failed event sink must also cancel its separate pending work.
                // Overflow, budget failures and request deadlines remain failures.
                if !(error is CancellationError) && error as? CoreFailure != .disconnected && error as? CoreFailure != .eventsUnavailable {
                    unexpected.increment()
                    print("STALLED_LIVE_EMISSION_FAILURE \(error)")
                }
            }
            if lifetime == .untilCancellation {
                var iterator = release.stream.makeAsyncIterator()
                _ = await iterator.next() // Never released by the successful test path.
                try Task.checkCancellation()
                throw CoreFailure.invalidState
            }
            let result = try parseHTTP(#"{"resultType":"complete","content":[]}"#)
            returned.increment()
            return result
        } catch is CancellationError {
            cancelled.increment()
            throw CancellationError()
        } catch {
            if error as? CoreFailure == .disconnected || error as? CoreFailure == .eventsUnavailable { disconnected.increment() }
            else { unexpected.increment() }
            throw error
        }
    }
    let core = try await httpCore(tools:[tool],events:EventPolicy(queuedBytes:2_097_152,principalBytes:4_194_304,logIntervalMilliseconds:1,logRedactor:{$0}))
    try await withHTTP(core,mode:.sse,io:1000,connections:1,
                       makeChannelTracker:observation?.tracker,observeBodyWrite:observation?.writer) { address,transport in
        let socket = try HTTPTestSocket(address,receiveWindow:1024); defer { socket.closeSocket() }
        socket.constrainReceiveWindow()
        let request = String(decoding:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),as:UTF8.self)
            .replacingOccurrences(of:"\"io.modelcontextprotocol/clientCapabilities\":{}",with:"\"io.modelcontextprotocol/logLevel\":\"debug\",\"io.modelcontextprotocol/clientCapabilities\":{}")
        try socket.request(Data(request.utf8),method:"tools/call")
        try await waitHTTP { entered.count == 1 }
        // Prove timeout cleanup before shutdown or reading from the stalled peer
        // can release pressure. In particular, no retained event or socket owner.
        try await waitHTTP({
            observation?.sample()
            let coreState = await core.activity,transportState = await transport.activity
            return coreState.active == 0 && coreState.queued == 0 && coreState.requests == 0 && coreState.leases == 0 &&
                coreState.bufferedBytes == 0 && coreState.eventBytes == 0 && coreState.subscriptions == 0 &&
                coreState.inspections == 0 && coreState.queuedInspections == 0 &&
                transportState.requests == 0 && transportState.connections == 0
        },milliseconds:10_000)
        observation?.afterStall()
        let partial = try await socket.receive()
        let timedOut = await transport.activity.writeTimeouts
        print("STALLED_WRITER lifetime=\(lifetime.rawValue) timeout=\(timedOut) returned=\(returned.count) cancelled=\(cancelled.count) disconnected=\(disconnected.count) unexpected=\(unexpected.count) attempted=\(attempted.count) admitted=\(admitted.count) filtered=\(filtered.count) received=\(partial.count)")
        #expect(timedOut == 1)
        #expect(entered.count == 1 && unexpected.count == 0 && admitted.count > 0)
        if lifetime == .untilCancellation {
            #expect(cancelled.count == 1 && returned.count == 0 && disconnected.count == 0)
        } else {
            // Queue admission does not acknowledge delivery. A finite provider
            // may already have returned when its still-owned writer times out.
            #expect(returned.count + cancelled.count + disconnected.count == 1)
            if returned.count == 1 { #expect(attempted.count == 32 && admitted.count == 32) }
        }
        #expect(!partial.isEmpty && partial.count < 32 * eventBytes)
        let body = String(decoding:partial,as:UTF8.self)
        #expect(body.components(separatedBy:"HTTP/1.1").count == 2 && !body.contains("\"resultType\":\"complete\""))
        // With one allowed connection, success proves admission recovers while
        // this same listener remains running. Shutdown has not been called.
        let recovered = try await curlHTTP(address,data:rpcHTTP())
        #expect(recovered.exit == 0 && recovered.status == 200)
        #expect(await transport.activity.writeTimeouts == 1)
        if observation != nil {
            // The peer can receive the terminal bytes before the observer
            // reports return. Await actual request-owner removal before checking
            // that all diagnostic invocations, including finish, have joined.
            try await waitHTTP { await transport.activity.requests == 0 }
        }
        observation?.afterRecovery()
    }
}

// Real listeners share process-global NIO resources; serialize independent cases.
// Each case still orchestrates its own concurrent requests/cancellation/shutdown.
#if DEBUG && os(Linux)
// CPW03-C1-R4. TEST-ONLY, source-bound writer characterization, never C2 admission.
// A real sampled epoch is retained through channelInactive; a writable break
// invalidates that epoch for a later terminal, even when the longest duration
// remains in diagnostic history. No synthetic NIO writability or SDK writes.
private final class CPW03C1R4Probe: Sendable {
    private struct Interval: Sendable {
        let epoch: Int
        let first: ContinuousClock.Instant
        var last: ContinuousClock.Instant
        var count = 1
        var qualifiedAt: ContinuousClock.Instant?
        var breakReason: String? // nil, channelInactive, writable, or epochChanged
        var breakAt: ContinuousClock.Instant?
    }
    private struct Pending: Sendable {
        let event: HTTPBodyWriteObservation
        let channel: any NIOCore.Channel
        let ordinal: Int
        var live: Interval?
        var previousLongest: Duration = .zero
        var writableBreaks = 0
    }
    private struct Terminal: Sendable {
        let kind: String
        let id: String
        let ordinal: Int
        let epoch: Int
        let status: String
        let continuity: String
        let overlapUs: Int64
        let c2Witness: CPW03C2EvidenceChecks.Witness?
        let ownerAbortWitness: HTTPShutdownAbortEvidence.Witness?
    }
    private struct State {
        let expectedKind: String
        var channel: (any NIOCore.Channel)?
        var traceChannel: UUID?
        var pressureBefore = -1
        var pressureAfter = -1
        var low = -1
        var high = -1
        var bad: [String] = []
        var epoch = 0
        var nonWritable = false
        var transitions = 0
        var writableTransitions = 0
        var inactiveEvents = 0
        var samples = 0
        var overlapSamples = 0
        var pending: [UUID: Pending] = [:]
        var enters: [String: Int] = [:]
        var returns: [String: Int] = [:]
        var throwsByKind: [String: Int] = [:]
        var terminalCorrelated: [String: Int] = [:]
        var longest: [String: Duration] = [:]
        var firstQualifiedByKind: [String: ContinuousClock.Instant] = [:]
        var terminals: [Terminal] = []
        mutating func invalidate(_ value: String) {
            if bad.count < 12 { bad.append(value) }
        }
        mutating func breakIntervals(reason: String, at now: ContinuousClock.Instant) {
            for id in Array(pending.keys) {
                guard var item = pending[id], var live = item.live else { continue }
                if live.breakReason != nil { continue }
                live.breakReason = reason
                live.breakAt = now
                if reason == "writable" || reason == "epochChanged" {
                    item.previousLongest = max(item.previousLongest, live.first.duration(to: live.last))
                    item.live = nil // disqualified prior epoch, retained only as history
                    item.writableBreaks += 1
                } else {
                    item.live = live // channelInactive retains real evidence, not a live channel
                }
                pending[id] = item
            }
        }
    }
    private let state: Mutex<State>
    init(expectedKind: String) { state = Mutex(State(expectedKind: expectedKind)) }

    private static func micros(_ value: Duration) -> Int64 {
        let c = value.components
        return c.seconds * 1_000_000 + c.attoseconds / 1_000_000_000_000
    }
    // Pure decision: the same predicate is used for real callbacks and explicit
    // negative controls. 'inactive' is only closure-correlated characterization.
    private static func qualifies(expected: String, actual: String, channel: Int,
                                 epoch: Int, observedEpoch: Int, samples: Int,
                                 overlapUs: Int64, breakReason: String,
                                 terminal: String, sameID: Bool, ordered: Bool) -> Bool {
        expected == actual && channel == 1 && epoch > 0 && epoch == observedEpoch &&
        samples >= 2 && overlapUs >= 20_000 &&
        (breakReason == "active" || breakReason == "channelInactive") &&
        terminal == "threw" && sameID && ordered
    }
    static func negativeControls(expected: String) -> Bool {
        func check(_ actual: String? = nil, _ channel: Int = 1, _ epoch: Int = 1,
                   _ observedEpoch: Int = 1, _ samples: Int = 12,
                   _ us: Int64 = 20_500, _ reason: String = "channelInactive",
                   _ terminal: String = "threw", _ id: Bool = true,
                   _ ordered: Bool = true) -> Bool {
            !qualifies(expected: expected, actual: actual ?? expected, channel: channel,
                       epoch: epoch, observedEpoch: observedEpoch, samples: samples,
                       overlapUs: us, breakReason: reason, terminal: terminal,
                       sameID: id, ordered: ordered)
        }
        let positive = !check()
        let wrongKind = check(expected == "head" ? "finish" : "head")
        let wrongChannel = check(nil, 2)
        let wrongEpoch = check(nil, 1, 2)
        let short = check(nil, 1, 1, 1, 12, 19_999)
        let returned = check(nil, 1, 1, 1, 12, 20_500, "channelInactive", "returned")
        let writableBreak = check(nil, 1, 1, 1, 12, 20_500, "writable")
        let wrongID = check(nil, 1, 1, 1, 12, 20_500, "channelInactive", "threw", false)
        let unordered = check(nil, 1, 1, 1, 12, 20_500, "channelInactive", "threw", true, false)
        let ok = positive && wrongKind && wrongChannel && wrongEpoch && short &&
                 returned && writableBreak && wrongID && unordered
        print("CPW03_C1_R4_NEGATIVE kind=\(expected) positive=\(positive) wrongKind=\(wrongKind) wrongChannel=\(wrongChannel) wrongEpoch=\(wrongEpoch) short=\(short) returned=\(returned) writableBreak=\(writableBreak) wrongID=\(wrongID) unordered=\(unordered)")
        return ok
    }

    func rememberTraceChannel(_ channel: any NIOCore.Channel, id: UUID?) {
        state.withLock { s in
            guard let first = s.channel, ObjectIdentifier(first) == ObjectIdentifier(channel) else { return }
            guard let id, s.traceChannel == nil else { s.invalidate("invalid C2 trace channel binding"); return }
            s.traceChannel = id
        }
    }
    var firstTraceChannel: UUID? { state.withLock { $0.traceChannel } }
    func retainedWitness(_ kind: String, id: String) -> CPW03C2EvidenceChecks.Witness? {
        state.withLock { s in s.terminals.first { $0.kind == kind && $0.id == id }?.c2Witness }
    }
    func retainedOwnerAbortWitness(id: UUID) -> HTTPShutdownAbortEvidence.Witness? {
        state.withLock { s in s.terminals.first { $0.kind == "body" && $0.id == id.uuidString }?.ownerAbortWitness }
    }
    func accepted(_ channel: any NIOCore.Channel) {
        let ordinal = state.withLock { s -> Int in
            if s.channel != nil { return 2 }
            s.channel = channel
            return 1
        }
        guard ordinal == 1 else { return }
        guard channel.eventLoop.inEventLoop else {
            state.withLock { $0.invalidate("tracker callback outside event loop") }; return
        }
        do { try channel.pipeline.syncOperations.addHandler(CPW03C1R4WritabilityObserver(probe:self)) }
        catch { state.withLock { $0.invalidate("observer installation failed: \(error)") }; return }
        guard let options = channel.syncOptions else {
            state.withLock { $0.invalidate("no synchronous POSIX socket options") }; return
        }
        do {
            let option = ChannelOptions.socketOption(.so_sndbuf)
            let before = try options.getOption(option)
            try options.setOption(option,value:16_384)
            try options.setOption(ChannelOptions.writeBufferWaterMark,value:.init(low:8_192,high:16_384))
            let after = try options.getOption(option)
            let mark = try options.getOption(ChannelOptions.writeBufferWaterMark)
            state.withLock { s in
                s.pressureBefore = Int(before)
                s.pressureAfter = Int(after)
                s.low = mark.low
                s.high = mark.high
                if after <= 0 || after > 65_536 || mark.low != 8_192 || mark.high != 16_384 {
                    s.invalidate("pressure options did not round-trip")
                }
            }
        } catch { state.withLock { $0.invalidate("pressure option failure: \(error)") } }
    }

    func writability(_ channel: any NIOCore.Channel) {
        state.withLock { s in
            guard let first = s.channel, ObjectIdentifier(first) == ObjectIdentifier(channel) else { return }
            if !channel.isActive {
                s.breakIntervals(reason: "channelInactive", at: .now)
                s.nonWritable = false
            } else if channel.isWritable {
                if s.nonWritable {
                    s.writableTransitions += 1
                    s.breakIntervals(reason: "writable", at: .now)
                }
                s.nonWritable = false
            } else if !s.nonWritable {
                s.nonWritable = true
                s.epoch += 1
                s.transitions += 1
            }
        }
    }
    func channelInactive(_ channel: any NIOCore.Channel) {
        state.withLock { s in
            guard let first = s.channel, ObjectIdentifier(first) == ObjectIdentifier(channel) else { return }
            s.inactiveEvents += 1
            s.breakIntervals(reason: "channelInactive", at: .now)
        }
    }

    func record(_ channel: any NIOCore.Channel, _ event: HTTPBodyWriteObservation) {
        let kind = String(describing:event.kind)
        let marker = state.withLock { s -> String? in
            guard let first = s.channel, ObjectIdentifier(first) == ObjectIdentifier(channel) else { return nil }
            switch event.phase {
            case .entered:
                s.enters[kind,default:0] += 1
                guard s.pending[event.id] == nil, s.pending.count < 16 else {
                    s.invalidate("duplicate/excess pending invocation"); return nil
                }
                s.pending[event.id] = Pending(event:event,channel:channel,ordinal:s.enters[kind,default:0])
                return nil
            case .returned, .threw:
                guard let item = s.pending.removeValue(forKey:event.id),
                      item.event.kind == event.kind, item.event.bytes == event.bytes,
                      event.at >= item.event.at else {
                    s.invalidate("unmatched terminal callback kind=\(kind)"); return nil
                }
                let terminal = event.phase == .threw ? "threw" : "returned"
                if event.phase == .returned { s.returns[kind,default:0] += 1 }
                else { s.throwsByKind[kind,default:0] += 1 }
                let interval = item.live
                let overlapUs = interval.map { Self.micros($0.first.duration(to:$0.last)) } ?? 0
                let durationUs = max(overlapUs, Self.micros(item.previousLongest))
                let reason: String = interval?.breakReason ??
                    (channel.isActive ? (channel.isWritable ? "writable" : "active") : "channelInactive")
                let ordered = interval.map { $0.first >= item.event.at && event.at >= $0.last &&
                    ($0.qualifiedAt == nil || event.at >= $0.qualifiedAt!) } ?? false
                let candidate = interval.map { v in
                    v.qualifiedAt != nil && Self.qualifies(expected:s.expectedKind,actual:kind,
                        channel:1,epoch:v.epoch,observedEpoch:v.epoch,samples:v.count,
                        overlapUs:overlapUs,breakReason:reason,terminal:terminal,
                        sameID:item.event.id == event.id,ordered:ordered)
                } ?? false
                if candidate { s.terminalCorrelated[kind,default:0] += 1 }
                if event.phase == .threw || (interval?.qualifiedAt != nil) {
                    if s.terminals.count < 32 {
                        var c2Witness: CPW03C2EvidenceChecks.Witness?
                        if candidate, reason == "channelInactive", let interval,
                           let qualified = interval.qualifiedAt, let inactive = interval.breakAt,
                           let channel = s.traceChannel, let traceKind = HTTPWriteTrace.Kind(rawValue:kind) {
                            c2Witness = .init(invocation:.init(traceKind,id:event.id),channel:channel,
                                first:interval.first,last:interval.last,qualified:qualified,inactive:inactive,
                                terminal:event.at,samples:interval.count,breaks:item.writableBreaks,epoch:interval.epoch)
                        }
                        var ownerAbortWitness: HTTPShutdownAbortEvidence.Witness?
                        if candidate, kind == "body", let interval, let qualified = interval.qualifiedAt,
                           let channel = s.traceChannel {
                            ownerAbortWitness = .init(id:event.id,channel:channel,first:interval.first,
                                last:interval.last,qualified:qualified,terminal:event.at,
                                continuity:reason,inactive:interval.breakAt,samples:interval.count,
                                breaks:item.writableBreaks,epoch:interval.epoch)
                        }
                        s.terminals.append(Terminal(kind:kind,id:event.id.uuidString,
                            ordinal:item.ordinal,epoch:interval?.epoch ?? 0,
                            status:terminal,continuity:reason,overlapUs:overlapUs,c2Witness:c2Witness,
                            ownerAbortWitness:ownerAbortWitness))
                    }
                    let elapsedEntryUs = Self.micros(item.event.at.duration(to:event.at))
                    let sampleStartUs = interval.map { Self.micros(item.event.at.duration(to:$0.first)) } ?? -1
                    let sampleEndUs = interval.map { Self.micros(item.event.at.duration(to:$0.last)) } ?? -1
                    let qualifiedAtUs = interval.flatMap { $0.qualifiedAt }.map {
                        Self.micros(item.event.at.duration(to:$0)) } ?? -1
                    return "CPW03_C1_R4_TERMINAL kind=\(kind) id=\(event.id.uuidString) ordinal=\(item.ordinal) channel=1 epoch=\(interval?.epoch ?? 0) bytes=\(event.bytes) terminal=\(terminal) continuity=\(reason) overlapUs=\(overlapUs) historicalLongestUs=\(durationUs) samples=\(interval?.count ?? 0) qualified=\(interval?.qualifiedAt != nil) correlated=\(candidate) writableBreaks=\(item.writableBreaks) firstSampleAfterEnterUs=\(sampleStartUs) lastSampleAfterEnterUs=\(sampleEndUs) qualifiedAfterEnterUs=\(qualifiedAtUs) terminalAfterEnterUs=\(elapsedEntryUs)"
                }
                return nil
            }
        }
        if let marker { print(marker) }
    }

    func sample() {
        state.withLock { s in
            guard let channel = s.channel else { return }
            s.samples += 1
            let now = ContinuousClock.now
            let active = channel.isActive
            let writable = channel.isWritable
            if !active { s.breakIntervals(reason: "channelInactive", at: now) }
            else if writable || !s.nonWritable {
                s.breakIntervals(reason: "writable", at: now)
            }
            guard active && !writable && s.nonWritable && s.epoch > 0 else { return }
            for id in Array(s.pending.keys) {
                guard var item = s.pending[id] else { continue }
                if item.live?.epoch != s.epoch || item.live == nil {
                    if let prior = item.live {
                        item.previousLongest = max(item.previousLongest,prior.first.duration(to:prior.last))
                        item.writableBreaks += 1
                    }
                    item.live = Interval(epoch:s.epoch,first:now,last:now)
                } else if var live = item.live, live.breakReason == nil {
                    live.last = now
                    live.count += 1
                    let elapsed = live.first.duration(to:now)
                    if live.qualifiedAt == nil && elapsed >= .milliseconds(20) {
                        live.qualifiedAt = now
                        let kind = String(describing:item.event.kind)
                        if s.firstQualifiedByKind[kind] == nil { s.firstQualifiedByKind[kind] = now }
                    }
                    item.live = live
                    let kind = String(describing:item.event.kind)
                    s.longest[kind] = max(s.longest[kind] ?? .zero,elapsed)
                }
                s.pending[id] = item
                s.overlapSamples += 1
            }
        }
    }

    struct Target: Sendable {
        let pending: Int
        let entered: Int
        let returned: Int
        let threw: Int
        let correlated: Int
        let epoch: Int
        let firstQualified: ContinuousClock.Instant?
        let lastTerminalID: String
        let lastTerminalContinuity: String
        let nonWritableTransitions: Int
        let writableTransitions: Int
        let invalid: [String]
    }
    func target(_ kind: String) -> Target {
        state.withLock { s in
            let last = s.terminals.last { $0.kind == kind && $0.status == "threw" }
            return Target(pending:s.pending.values.filter { String(describing:$0.event.kind) == kind }.count,
                entered:s.enters[kind,default:0],returned:s.returns[kind,default:0],
                threw:s.throwsByKind[kind,default:0],correlated:s.terminalCorrelated[kind,default:0],
                epoch:s.epoch,firstQualified:s.firstQualifiedByKind[kind],
                lastTerminalID:last?.id ?? "none",lastTerminalContinuity:last?.continuity ?? "none",
                nonWritableTransitions:s.transitions,writableTransitions:s.writableTransitions,invalid:s.bad)
        }
    }
    func printSummary(_ kind: String, _ phase: String) {
        let value=state.withLock { s in
            "kind=\(kind) phase=\(phase) accepted=\(s.channel == nil ? 0 : 1) sndbufBefore=\(s.pressureBefore) sndbufAfter=\(s.pressureAfter) low=\(s.low) high=\(s.high) transitions=\(s.transitions) writableTransitions=\(s.writableTransitions) inactiveEvents=\(s.inactiveEvents) epoch=\(s.epoch) samples=\(s.samples) overlapSamples=\(s.overlapSamples) pending=\(s.pending.count) enters=\(s.enters) returns=\(s.returns) throws=\(s.throwsByKind) correlated=\(s.terminalCorrelated) longest=\(s.longest) invalid=\(s.bad)"
        }
        print("CPW03_C1_R4_DIAGNOSTICS \(value)")
    }
    func release() { state.withLock { $0.channel = nil; $0.pending.removeAll() } }
}
private final class CPW03C1R4WritabilityObserver: ChannelInboundHandler, Sendable {
    typealias InboundIn = NIOAny
    let probe: CPW03C1R4Probe
    init(probe: CPW03C1R4Probe) { self.probe = probe }
    func channelWritabilityChanged(context: ChannelHandlerContext) {
        probe.writability(context.channel)
        context.fireChannelWritabilityChanged()
    }
    func channelInactive(context: ChannelHandlerContext) {
        probe.channelInactive(context.channel)
        context.fireChannelInactive()
    }
    func channelRead(context: ChannelHandlerContext, data: NIOAny) { context.fireChannelRead(data) }
}

// C1-R4 is independent characterization only, never a qualifying C2 gate.
// Call-boundary overlap is not an internal NIO continuation or kernel trace.
private func characterizeCPW03C1R4(_ kind: HTTPBodyWriteObservation.Kind) async throws {
    let kindName = String(describing:kind)
    let prefills = kind == .head ? [400, 408, 416, 418, 419] : [0]
    for prefill in prefills {
        let core = try await httpCore()
        let probe = CPW03C1R4Probe(expectedKind:kindName)
        defer { probe.release() }
        try await withHTTP(core, io:1_000, connections:1,
            makeChannelTracker: { limit in HTTPChannelTracker(limit: limit, afterInsert: { probe.accepted($0) }) },
            observeBodyWrite: { channel, event in probe.record(channel,event) }
        ) { address, transport in
            let socket = try HTTPTestSocket(address, receiveWindow:1_024)
            defer { socket.closeSocket() }
            socket.constrainReceiveWindow()
            let notification = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
            let limit = kind == .staticResponse ? 512 : (kind == .head ? prefill + 1 : 256)
            var acceptedForSend = 0
            var acceptedStaticForSend = 0
            do {
                if kind == .staticResponse || kind == .head {
                    for _ in 0..<(kind == .staticResponse ? limit : prefill) {
                        try socket.request(notification,method:"notifications/cancelled")
                        acceptedForSend += 1
                        acceptedStaticForSend += 1
                    }
                    if kind == .head {
                        try socket.request(rpcHTTP(id:90_001),method:"tools/list")
                        acceptedForSend += 1
                    }
                } else {
                    for i in 1...limit {
                        try socket.request(rpcHTTP(id:i),method:"tools/list")
                        acceptedForSend += 1
                    }
                }
            } catch {
                print("CPW03_C1_R4_SEND_STOP kind=\(kindName) prefill=\(prefill) acceptedForSend=\(acceptedForSend) error=\(error)")
            }
            print("CPW03_C1_R4_STIMULUS kind=\(kindName) prefill=\(prefill) planned=\(limit) acceptedForSend=\(acceptedForSend) acceptedStaticForSend=\(acceptedStaticForSend)")
            #expect(CPW03C1R4Probe.negativeControls(expected:kindName))
            let hardStop = ContinuousClock.now.advanced(by:.seconds(6))
            var ticks = 0
            while ContinuousClock.now < hardStop {
                probe.sample()
                let target = probe.target(kindName)
                if let first = target.firstQualified,
                   ContinuousClock.now >= first.advanced(by:.milliseconds(1_750)) { break }
                ticks += 1
                try await Task.sleep(for:.milliseconds(2))
            }
            // Every field here is captured before ANY test-side socket close.
            let timeoutBefore = await transport.activity.writeTimeouts
            let target = probe.target(kindName)
            let staticTarget = probe.target("staticResponse")
            let finishTarget = probe.target("finish")
            print("CPW03_C1_R4_TARGET kind=\(kindName) prefill=\(prefill) targetEntered=\(target.entered) targetReturned=\(target.returned) targetThrew=\(target.threw) targetPending=\(target.pending) targetCorrelated=\(target.correlated) lastThrowID=\(target.lastTerminalID) lastThrowContinuity=\(target.lastTerminalContinuity) epoch=\(target.epoch) transitions=\(target.nonWritableTransitions) writableTransitions=\(target.writableTransitions) staticEntered=\(staticTarget.entered) finishEntered=\(finishTarget.entered) timeoutBeforeClose=\(timeoutBefore) samples=\(ticks) invalidCount=\(target.invalid.count)")
            probe.printSummary(kindName,"preclose")
            socket.closeSocket()
            do { try await waitHTTP({ await transport.activity.connections == 0 },milliseconds:10_000) }
            catch {
                print("CPW03_C1_R4_DRAIN_ERROR kind=\(kindName) prefill=\(prefill) error=\(error)")
                Issue.record("C1-R4 physical connection did not drain: \(error)")
            }
            let timeoutAfter = await transport.activity.writeTimeouts
            print("CPW03_C1_R4_AFTER_CLOSE kind=\(kindName) prefill=\(prefill) timeoutAfterClose=\(timeoutAfter)")
            do {
                let control = try await curlHTTP(address,data:rpcHTTP())
                print("CPW03_C1_R4_RECOVERY kind=\(kindName) prefill=\(prefill) exit=\(control.exit) status=\(control.status)")
                #expect(control.exit == 0 && control.status == 200)
            } catch {
                print("CPW03_C1_R4_RECOVERY_ERROR kind=\(kindName) prefill=\(prefill) error=\(error)")
                Issue.record("C1-R4 listener recovery failed: \(error)")
            }
            probe.printSummary(kindName,"recovery")
        }
    }
}

private func qualifyCPW03C2(_ kind: HTTPBodyWriteObservation.Kind) async throws {
    let kindName = String(describing:kind)
    let prefill = kind == .head ? 419 : 0
    let core = try await httpCore()
    let probe = CPW03C1R4Probe(expectedKind:kindName)
    let trace = HTTPWriteTrace()
    let saved = Mutex<CPW03C2EvidenceChecks.Witness?>(nil)
    defer { probe.release() }
    try await withHTTP(core, io:1_000, connections:1,
        makeChannelTracker: { limit in HTTPChannelTracker(limit: limit, afterInsert: { channel in
            probe.accepted(channel)
            probe.rememberTraceChannel(channel,id:trace.identity(for:ObjectIdentifier(channel)))
        }) }, observeBodyWrite: { channel,event in probe.record(channel,event) }, writeTrace:trace
    ) { address,transport in
        let socket = try HTTPTestSocket(address, receiveWindow:1_024)
        defer { socket.closeSocket() }
        socket.constrainReceiveWindow()
        let notification = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
        let limit = kind == .staticResponse ? 512 : (kind == .head ? prefill + 1 : 256)
        var sent = 0
        do {
            if kind == .staticResponse || kind == .head {
                for _ in 0..<(kind == .staticResponse ? limit : prefill) {
                    try socket.request(notification,method:"notifications/cancelled"); sent += 1
                }
                if kind == .head { try socket.request(rpcHTTP(id:90_001),method:"tools/list"); sent += 1 }
            } else {
                for i in 1...limit { try socket.request(rpcHTTP(id:i),method:"tools/list"); sent += 1 }
            }
        } catch { print("CPW03_C2_SEND_STOP kind=\(kindName) sent=\(sent) error=\(error)") }
        print("CPW03_C2_STIMULUS kind=\(kindName) prefill=\(prefill) planned=\(limit) sent=\(sent)")
        #expect(CPW03C1R4Probe.negativeControls(expected:kindName))
        let hardStop = ContinuousClock.now.advanced(by:.seconds(6))
        while ContinuousClock.now < hardStop {
            probe.sample()
            if let first = probe.target(kindName).firstQualified,
               ContinuousClock.now >= first.advanced(by:.milliseconds(1_750)) { break }
            try await Task.sleep(for:.milliseconds(2))
        }
        let target = probe.target(kindName)
        let timeoutBefore = await transport.activity.writeTimeouts
        let witness = probe.retainedWitness(kindName,id:target.lastTerminalID)
        saved.withLock { $0 = witness }
        print("CPW03_C2_PRECLOSE kind=\(kindName) id=\(target.lastTerminalID) correlated=\(target.correlated) pending=\(target.pending) invalid=\(target.invalid.count) globalTimeout=\(timeoutBefore)")
        if let witness {
            // Wait for actual owner drain while the test peer is still open.
            do { try await waitHTTP({ let a = await transport.activity; return a.connections == 0 && a.requests == 0 },milliseconds:10_000) }
            catch { Issue.record("C2 owner drain before peer close failed: \(error)") }
            let errors = CPW03C2EvidenceChecks.target(trace.snapshot,witness,budget:.milliseconds(1_000),final:false)
            print("CPW03_C2_PRECLOSE_CHECK errors=\(errors.joined(separator:","))")
            #expect(errors.isEmpty && target.correlated == 1 && target.pending == 0 && target.invalid.isEmpty && timeoutBefore == 1)
            // No reading before the retained physical witness and source-owned
            // expiry/close. Capture only the bounded observed wire prefix/EOF.
            if errors.isEmpty {
                do {
                    let wire = try await socket.receive(maximum:1_048_576)
                    print("CPW03_C2_WIRE kind=\(kindName) bytes=\(wire.count) data=\(wire.base64EncodedString())")
                    #expect(!wire.isEmpty && wire.count < 1_048_576)
                } catch { Issue.record("C2 wire capture did not reach bounded EOF: \(error)") }
            }
        } else {
            print("CPW03_C2_WITNESS_NOT_REPRODUCED kind=\(kindName)")
            Issue.record("C2 fixed stimulus did not reproduce a retained channelInactive target witness")
        }
        trace.record(.testPeerClose,channel:probe.firstTraceChannel)
        socket.closeSocket()
        do { try await waitHTTP({ await transport.activity.connections == 0 },milliseconds:10_000) }
        catch { Issue.record("C2 physical connection did not drain: \(error)") }
        let timeoutAfter = await transport.activity.writeTimeouts
        #expect(timeoutAfter == timeoutBefore)
        do {
            let control = try await curlHTTP(address,data:rpcHTTP())
            print("CPW03_C2_RECOVERY exit=\(control.exit) status=\(control.status)")
            #expect(control.exit == 0 && control.status == 200)
            if control.exit == 0 && control.status == 200 { trace.record(.testRecovery) }
        } catch { Issue.record("C2 listener recovery failed: \(error)") }
    }
    let final = trace.snapshot
    let witness = saved.withLock { $0 }
    let errors = CPW03C2EvidenceChecks.joined(final) + (witness.map {
        CPW03C2EvidenceChecks.target(final,$0,budget:.milliseconds(1_000),final:true)
    } ?? ["missing_target_witness"])
    CPW03C2EvidenceChecks.dump(final,witness:witness)
    print("CPW03_C2_FINAL errors=\(errors.joined(separator:","))")
    #expect(errors.isEmpty)
}


// R1-specific test socket interface. Original R0 receive() semantics retained.
private extension HTTPTestSocket {
    func c2r1ReceiveWindow() -> Int32 {
        let fd = descriptor.withLock { $0 }
        var value: Int32 = -1
        var length = socklen_t(MemoryLayout<Int32>.size)
        guard Glibc.getsockopt(fd,SOL_SOCKET,SO_RCVBUF,&value,&length) == 0,
              length == socklen_t(MemoryLayout<Int32>.size) else { return -1 }
        return value
    }
    @concurrent func c2r1Capture() async -> CPW03C2R1WireCapture {
        let fd = descriptor.withLock { $0 }
        return await withCheckedContinuation { (continuation: CheckedContinuation<CPW03C2R1WireCapture,Never>) in
            let thread = Thread { continuation.resume(returning: CPW03C2R1WireCapture.read(fd)) }
            thread.name = "MCP C2 R1 bounded wire capture"
            thread.start()
        }
    }
}

private func qualifyCPW03C2R1(_ kind: HTTPBodyWriteObservation.Kind, prefill: Int) async throws {
    let kindName = String(describing:kind)
    #expect(kind == .head ? (417...421).contains(prefill) : prefill == 0)
    let core = try await httpCore()
    let probe = CPW03C1R4Probe(expectedKind:kindName)
    let trace = HTTPWriteTrace()
    let saved = Mutex<CPW03C2EvidenceChecks.Witness?>(nil)
    defer { probe.release() }
    try await withHTTP(core, io:1_000, connections:1,
        makeChannelTracker: { limit in HTTPChannelTracker(limit: limit, afterInsert: { channel in
            probe.accepted(channel)
            probe.rememberTraceChannel(channel,id:trace.identity(for:ObjectIdentifier(channel)))
        }) }, observeBodyWrite: { channel,event in probe.record(channel,event) }, writeTrace:trace
    ) { address,transport in
        let socket = try HTTPTestSocket(address, receiveWindow:1_024)
        defer { socket.closeSocket() }
        socket.constrainReceiveWindow()
        let actualWindow = socket.c2r1ReceiveWindow()
        print("CPW03_C2_R1_SOCKET receiveRequested=1024 receiveActual=\(actualWindow)")
        #expect(actualWindow > 0 && actualWindow <= 65_536)
        let notification = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
        let limit = kind == .staticResponse ? 512 : (kind == .head ? prefill + 1 : 256)
        var sent = 0
        do {
            if kind == .staticResponse || kind == .head {
                for _ in 0..<(kind == .staticResponse ? limit : prefill) {
                    try socket.request(notification,method:"notifications/cancelled"); sent += 1
                }
                if kind == .head { try socket.request(rpcHTTP(id:90_001),method:"tools/list"); sent += 1 }
            } else {
                for i in 1...limit { try socket.request(rpcHTTP(id:i),method:"tools/list"); sent += 1 }
            }
        } catch { print("CPW03_C2_SEND_STOP kind=\(kindName) sent=\(sent) error=\(error)") }
        print("CPW03_C2_STIMULUS kind=\(kindName) prefill=\(prefill) planned=\(limit) sent=\(sent)")
        #expect(CPW03C1R4Probe.negativeControls(expected:kindName))
        if kind == .head { #expect(sent == prefill + 1) }
        let hardStop = ContinuousClock.now.advanced(by:.seconds(6))
        while ContinuousClock.now < hardStop {
            probe.sample()
            if let first = probe.target(kindName).firstQualified,
               ContinuousClock.now >= first.advanced(by:.milliseconds(1_750)) { break }
            try await Task.sleep(for:.milliseconds(2))
        }
        let target = probe.target(kindName)
        let timeoutBefore = await transport.activity.writeTimeouts
        probe.printSummary(kindName,"r1-preclose")
        let witness = probe.retainedWitness(kindName,id:target.lastTerminalID)
        saved.withLock { $0 = witness }
        print("CPW03_C2_PRECLOSE kind=\(kindName) id=\(target.lastTerminalID) correlated=\(target.correlated) pending=\(target.pending) invalid=\(target.invalid.count) globalTimeout=\(timeoutBefore)")
        if let witness {
            // Wait for actual owner drain while the test peer is still open.
            do { try await waitHTTP({ let a = await transport.activity; return a.connections == 0 && a.requests == 0 },milliseconds:10_000) }
            catch { Issue.record("C2 owner drain before peer close failed: \(error)") }
            let errors = CPW03C2EvidenceChecks.target(trace.snapshot,witness,budget:.milliseconds(1_000),final:false)
            print("CPW03_C2_PRECLOSE_CHECK errors=\(errors.joined(separator:","))")
            #expect(errors.isEmpty && target.correlated == 1 && target.pending == 0 && target.invalid.isEmpty && timeoutBefore == 1)
            // No reading before the retained witness and source-owned close.
            // Capture starts only after the actual physical and logical drain.
            if errors.isEmpty && target.correlated == 1 && target.pending == 0 && target.invalid.isEmpty && timeoutBefore == 1 {
                let started = ContinuousClock.now
                let capture = await socket.c2r1Capture()
                let ended = ContinuousClock.now
                if let origin = trace.snapshot.events.first?.at {
                    print("CPW03_C2_R1_CAPTURE id=\(witness.invocation.id) channel=\(witness.channel) terminal=\(capture.terminal.rawValue) errno=\(capture.errorNumber) startUs=\(CPW03C2EvidenceChecks.microseconds(origin,started)) endUs=\(CPW03C2EvidenceChecks.microseconds(origin,ended)) elapsedUs=\(capture.elapsedUs)")
                } else { Issue.record("C2 R1 missing capture clock origin") }
                // Always retain every received byte, including RED outcomes.
                print("CPW03_C2_WIRE kind=\(kindName) bytes=\(capture.bytes.count) data=\(capture.bytes.base64EncodedString())")
                #expect(capture.admissibleTerminal && capture.bytes.count < 1_048_576)
            }
        } else {
            print("CPW03_C2_WITNESS_NOT_REPRODUCED kind=\(kindName)")
            Issue.record("C2 fixed stimulus did not reproduce a retained channelInactive target witness")
        }
        trace.record(.testPeerClose,channel:probe.firstTraceChannel)
        socket.closeSocket()
        do { try await waitHTTP({ await transport.activity.connections == 0 },milliseconds:10_000) }
        catch { Issue.record("C2 physical connection did not drain: \(error)") }
        let timeoutAfter = await transport.activity.writeTimeouts
        #expect(timeoutAfter == timeoutBefore)
        do {
            let control = try await curlHTTP(address,data:rpcHTTP())
            print("CPW03_C2_RECOVERY exit=\(control.exit) status=\(control.status)")
            #expect(control.exit == 0 && control.status == 200)
            if control.exit == 0 && control.status == 200 { trace.record(.testRecovery) }
        } catch { Issue.record("C2 listener recovery failed: \(error)") }
    }
    let final = trace.snapshot
    let witness = saved.withLock { $0 }
    let errors = CPW03C2EvidenceChecks.joined(final) + (witness.map {
        CPW03C2EvidenceChecks.target(final,$0,budget:.milliseconds(1_000),final:true)
    } ?? ["missing_target_witness"])
    CPW03C2EvidenceChecks.dump(final,witness:witness)
    print("CPW03_C2_FINAL errors=\(errors.joined(separator:","))")
    #expect(errors.isEmpty)
}

// R2: actual NIO queued-byte feedback; original R0/R1 helpers stay intact.
private extension CPW03C1R4Probe {
    func ownerPendingBody() -> UUID? {
        state.withLock { s in
            guard let channel = s.channel, channel.isActive, !channel.isWritable else { return nil }
            let matches = s.pending.values.filter { item in
                item.event.kind == .body && item.live?.qualifiedAt != nil && item.live?.breakReason == nil
            }
            return matches.count == 1 ? matches.first?.event.id : nil
        }
    }
    func r2State(_ channel: any NIOCore.Channel, queued: Int) -> CPW03C2R2Pressure.State {
        state.withLock { s in
            .init(active:channel.isActive,writable:channel.isWritable,queued:queued,
                  entered:s.enters["staticResponse",default:0],returned:s.returns["staticResponse",default:0],
                  pending:s.pending.count,threw:s.throwsByKind.values.reduce(0,+),invalid:s.bad.count)
        }
    }
    func r2Sample() async throws -> CPW03C2R2Pressure.State? {
        guard let channel = state.withLock({ $0.channel }) else { return nil }
        return try await channel.eventLoop.submit { [self] () throws -> CPW03C2R2Pressure.State? in
            guard channel.isActive else { return r2State(channel,queued:0) }
            guard let options = channel.syncOptions else { throw CoreFailure.deadline }
            return r2State(channel,queued:try options.getOption(ChannelOptions.bufferedWritableBytes))
        }.get()
    }
    func r2Arm(sent: Int, unread: Int32) async throws -> (CPW03C2R2Pressure.State, CPW03C2R2Pressure.Mark, ContinuousClock.Instant)? {
        guard let channel = state.withLock({ $0.channel }) else { return nil }
        return try await channel.eventLoop.submit { [self] () throws -> (CPW03C2R2Pressure.State, CPW03C2R2Pressure.Mark, ContinuousClock.Instant)? in
            guard channel.isActive else { return nil }
            guard let options = channel.syncOptions else { throw CoreFailure.deadline }
            let snapshot = r2State(channel,queued:try options.getOption(ChannelOptions.bufferedWritableBytes))
            guard let mark = CPW03C2R2Pressure.mark(snapshot,sent:sent,unread:unread) else { return nil }
            let previous = try options.getOption(ChannelOptions.writeBufferWaterMark)
            guard previous.low == 8_192 && previous.high == 16_384 else { throw CoreFailure.deadline }
            try options.setOption(ChannelOptions.writeBufferWaterMark,value:.init(low:mark.low,high:mark.high))
            let actual = try options.getOption(ChannelOptions.writeBufferWaterMark)
            guard actual.low == mark.low && actual.high == mark.high && channel.isActive && channel.isWritable else { throw CoreFailure.deadline }
            return (snapshot,mark,ContinuousClock.now)
        }.get()
    }
}
private extension HTTPTestSocket {
    func r2TCP() -> CPW03C2R2Pressure.TCP { CPW03C2R2Pressure.TCP.sample(descriptor.withLock { $0 }) }
    func r2ConfigureDrain(expand: Bool, closureVerified: Bool) -> CPW03C2R2Pressure.Drain {
        CPW03C2R2Pressure.Drain.configure(descriptor.withLock { $0 },expand:expand,closureVerified:closureVerified)
    }
}

/// One outstanding notification while preparing pressure. Only after a real
/// backlog and a quiescent exchange boundary, arm a one-time watermark above
/// current queue length. In boundary mode enqueue one further notification
/// immediately before the single HEAD target to test the real crossing boundary.
/// No response reads, held promises, injected writes, or forced closes here.
private func c2r2HeadStimulus(_ socket: HTTPTestSocket, _ probe: CPW03C1R4Probe, _ trace: HTTPWriteTrace,
                              strategy: CPW03C2R2Pressure.Strategy) async throws -> (prefill: Int, sent: Int, armed: Bool) {
    let notice = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
    let until = ContinuousClock.now.advanced(by:.seconds(15))
    var sent = 0
    func joined(_ count: Int) -> Bool {
        guard let ch = probe.firstTraceChannel else { return false }
        let e = trace.snapshot.events.filter { $0.channel == ch }
        return e.filter { $0.phase == .senderTaken }.count == count &&
            e.filter { $0.phase == .exchangeExited }.count == count &&
            e.filter { $0.phase == .sdkReturned && $0.invocation?.kind == .staticResponse }.count == count &&
            !e.contains { $0.phase == .expired }
    }
    do {
    while sent < CPW03C2R2Pressure.maximumPrefill-1 && ContinuousClock.now < until {
        try socket.request(notice,method:"notifications/cancelled"); sent += 1
        var snapshot: CPW03C2R2Pressure.State?
        let step = min(until,ContinuousClock.now.advanced(by:.milliseconds(1_500)))
        while ContinuousClock.now < step {
            probe.sample()
            if let s = try await probe.r2Sample() {
                if !s.active || s.threw > 0 || s.invalid > 0 { break }
                if s.returned == sent && s.entered == sent && s.pending == 0 && joined(sent) { snapshot = s; break }
            }
            try await Task.sleep(for:.milliseconds(2))
        }
        guard let s = snapshot, s.quiescent(sent:sent) else {
            print("CPW03_C2_R2_PRESSURE_STOP reason=prior_exchange_not_quiescent sent=\(sent)")
            return (sent,sent,false)
        }
        let tcp = socket.r2TCP()
        guard tcp.valid else { print("CPW03_C2_R2_PRESSURE_STOP reason=tcp_sample sent=\(sent)"); return (sent,sent,false) }
        if sent == 1 || sent % 32 == 0 || s.eligible(sent:sent,unread:tcp.unread) {
            print("CPW03_C2_R2_PRESSURE_SAMPLE sent=\(sent) queued=\(s.queued) active=\(s.active) writable=\(s.writable) returned=\(s.returned) pending=\(s.pending) \(tcp.fields)")
        }
        guard tcp.state == 1, s.eligible(sent:sent,unread:tcp.unread) else { continue }
        // Reobserve the same quiescent connection, not a transient flush.
        try await Task.sleep(for:.milliseconds(5))
        let second = socket.r2TCP()
        guard second.valid, second.state == 1, second.unread > 0, joined(sent),
              let channel = probe.firstTraceChannel, let origin = trace.snapshot.events.first?.at,
              let arm = try await probe.r2Arm(sent:sent,unread:second.unread) else { continue }
        let armedAt = arm.2
        print("CPW03_C2_R2_ARM strategy=\(strategy.rawValue) channel=\(channel) prefillCompleted=\(sent) queued=\(arm.0.queued) firstQueued=\(s.queued) low=\(arm.1.low) high=\(arm.1.high) active=\(arm.0.active) writable=\(arm.0.writable) returned=\(arm.0.returned) pending=\(arm.0.pending) atUs=\(CPW03C2EvidenceChecks.microseconds(origin,armedAt)) \(second.fields)")
        if strategy == .boundary { try socket.request(notice,method:"notifications/cancelled"); sent += 1 }
        let targetAt = ContinuousClock.now
        try socket.request(rpcHTTP(id:90_001),method:"tools/list")
        print("CPW03_C2_R2_TARGET strategy=\(strategy.rawValue) channel=\(channel) prefill=\(sent) atUs=\(CPW03C2EvidenceChecks.microseconds(origin,targetAt))")
        return (sent,sent+1,true)
    }
    } catch {
        print("CPW03_C2_R2_PRESSURE_STOP reason=stimulus_or_option_error sent=\(sent) error=\(error)")
        return (sent,sent,false)
    }
    print("CPW03_C2_R2_PRESSURE_STOP reason=bounded_pressure_not_reached sent=\(sent)")
    return (sent,sent,false)
}


private func qualifyCPW03C2R2(_ kind: HTTPBodyWriteObservation.Kind, strategy: CPW03C2R2Pressure.Strategy = .direct, expand: Bool) async throws {
    let kindName = String(describing:kind)
    let core = try await httpCore()
    let probe = CPW03C1R4Probe(expectedKind:kindName)
    let trace = HTTPWriteTrace()
    let saved = Mutex<CPW03C2EvidenceChecks.Witness?>(nil)
    defer { probe.release() }
    try await withHTTP(core, io:1_000, connections:1,
        makeChannelTracker: { limit in HTTPChannelTracker(limit: limit, afterInsert: { channel in
            probe.accepted(channel)
            probe.rememberTraceChannel(channel,id:trace.identity(for:ObjectIdentifier(channel)))
        }) }, observeBodyWrite: { channel,event in probe.record(channel,event) }, writeTrace:trace
    ) { address,transport in
        let socket = try HTTPTestSocket(address, receiveWindow:1_024)
        defer { socket.closeSocket() }
        socket.constrainReceiveWindow()
        let actualWindow = socket.c2r1ReceiveWindow()
        print("CPW03_C2_R1_SOCKET receiveRequested=1024 receiveActual=\(actualWindow)")
        let initialWindowOK: Bool = actualWindow > 0 && actualWindow <= 65_536
        #expect(initialWindowOK)
        let notification = Data(#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#.utf8)
        var prefill = 0, sent = 0, planned = 0
        var stimulusOK = initialWindowOK
        do {
            if kind == .head {
                let result = try await c2r2HeadStimulus(socket,probe,trace,strategy:strategy)
                prefill = result.prefill; sent = result.sent; planned = prefill+1; stimulusOK = stimulusOK && result.armed && sent == planned
            } else {
                // R1 stimuli retained as drain-only physical controls, not called adaptive.
                planned = kind == .staticResponse ? 512 : 256
                if kind == .staticResponse {
                    for _ in 0..<planned { try socket.request(notification,method:"notifications/cancelled"); sent += 1 }
                } else {
                    for i in 1...planned { try socket.request(rpcHTTP(id:i),method:"tools/list"); sent += 1 }
                }
            }
        } catch { stimulusOK = false; print("CPW03_C2_SEND_STOP kind=\(kindName) sent=\(sent) error=\(error)") }
        print("CPW03_C2_R2_MODE strategy=\(strategy.rawValue) expand=\(expand) kind=\(kindName) stimulusOK=\(stimulusOK)")
        print("CPW03_C2_STIMULUS kind=\(kindName) prefill=\(prefill) planned=\(planned) sent=\(sent)")
        #expect(CPW03C1R4Probe.negativeControls(expected:kindName))
        let stimulusCountOK: Bool = stimulusOK && sent > 0 && sent <= planned
        #expect(stimulusCountOK)
        let hardStop = ContinuousClock.now.advanced(by:.seconds(6))
        while ContinuousClock.now < hardStop {
            probe.sample()
            if let first = probe.target(kindName).firstQualified,
               ContinuousClock.now >= first.advanced(by:.milliseconds(1_750)) { break }
            try await Task.sleep(for:.milliseconds(2))
        }
        let target = probe.target(kindName)
        let timeoutBefore = await transport.activity.writeTimeouts
        probe.printSummary(kindName,"r2-preclose")
        let witness = probe.retainedWitness(kindName,id:target.lastTerminalID)
        saved.withLock { $0 = witness }
        print("CPW03_C2_PRECLOSE kind=\(kindName) id=\(target.lastTerminalID) correlated=\(target.correlated) pending=\(target.pending) invalid=\(target.invalid.count) globalTimeout=\(timeoutBefore)")
        if let witness {
            // Wait for actual owner drain while the test peer is still open.
            var ownerDrained = false
            do { try await waitHTTP({ let a = await transport.activity; return a.connections == 0 && a.requests == 0 },milliseconds:10_000); ownerDrained = true }
            catch { Issue.record("C2 owner drain before peer close failed: \(error)") }
            let errors = CPW03C2EvidenceChecks.target(trace.snapshot,witness,budget:.milliseconds(1_000),final:false)
            print("CPW03_C2_PRECLOSE_CHECK errors=\(errors.joined(separator:","))")
            let precloseOK: Bool = errors.isEmpty && target.correlated == 1 && target.pending == 0 && target.invalid.isEmpty && timeoutBefore == 1
            #expect(precloseOK)
            // No reading before the retained witness and source-owned close.
            // Capture starts only after the actual physical and logical drain.
            if stimulusOK && ownerDrained && precloseOK {
                let configureStarted = ContinuousClock.now
                let drain = socket.r2ConfigureDrain(expand:expand,closureVerified:true)
                let configureEnded = ContinuousClock.now
                if let origin = trace.snapshot.events.first?.at {
                    print("CPW03_C2_R2_DRAIN id=\(witness.invocation.id) channel=\(witness.channel) expand=\(expand) errno=\(drain.errorNumber) valid=\(drain.valid) before=\(drain.before.receive) after=\(drain.after.receive) unreadBefore=\(drain.before.unread) unreadAfter=\(drain.after.unread) stateBefore=\(drain.before.state) stateAfter=\(drain.after.state) rcvSpaceBefore=\(drain.before.rcvSpace) rcvSpaceAfter=\(drain.after.rcvSpace) startUs=\(CPW03C2EvidenceChecks.microseconds(origin,configureStarted)) endUs=\(CPW03C2EvidenceChecks.microseconds(origin,configureEnded))")
                } else { Issue.record("R2 missing drain clock origin") }
                #expect(drain.valid)
                // Even a failed option readback retains subsequent raw bytes as RED.
                let started = ContinuousClock.now
                let capture = await socket.c2r1Capture()
                let ended = ContinuousClock.now
                if let origin = trace.snapshot.events.first?.at {
                    print("CPW03_C2_R1_CAPTURE id=\(witness.invocation.id) channel=\(witness.channel) terminal=\(capture.terminal.rawValue) errno=\(capture.errorNumber) startUs=\(CPW03C2EvidenceChecks.microseconds(origin,started)) endUs=\(CPW03C2EvidenceChecks.microseconds(origin,ended)) elapsedUs=\(capture.elapsedUs)")
                } else { Issue.record("C2 R1 missing capture clock origin") }
                // Always retain every received byte, including RED outcomes.
                print("CPW03_C2_WIRE kind=\(kindName) bytes=\(capture.bytes.count) data=\(capture.bytes.base64EncodedString())")
                let afterCapture = socket.r2TCP()
                print("CPW03_C2_R2_TCP_AFTER \(afterCapture.fields)")
                let captureOK: Bool = capture.admissibleTerminal && capture.bytes.count < 1_048_576
                #expect(captureOK)
            }
        } else {
            print("CPW03_C2_WITNESS_NOT_REPRODUCED kind=\(kindName)")
            Issue.record("C2 R2 stimulus did not reproduce a retained channelInactive target witness")
        }
        trace.record(.testPeerClose,channel:probe.firstTraceChannel)
        socket.closeSocket()
        do { try await waitHTTP({ await transport.activity.connections == 0 },milliseconds:10_000) }
        catch { Issue.record("C2 physical connection did not drain: \(error)") }
        let timeoutAfter = await transport.activity.writeTimeouts
        #expect(timeoutAfter == timeoutBefore)
        do {
            let control = try await curlHTTP(address,data:rpcHTTP())
            print("CPW03_C2_RECOVERY exit=\(control.exit) status=\(control.status)")
            let recoveryOK: Bool = control.exit == 0 && control.status == 200
            #expect(recoveryOK)
            if recoveryOK { trace.record(.testRecovery) }
        } catch { Issue.record("C2 listener recovery failed: \(error)") }
    }
    let final = trace.snapshot
    let witness = saved.withLock { $0 }
    let errors = CPW03C2EvidenceChecks.joined(final) + (witness.map {
        CPW03C2EvidenceChecks.target(final,$0,budget:.milliseconds(1_000),final:true)
    } ?? ["missing_target_witness"])
    CPW03C2EvidenceChecks.dump(final,witness:witness)
    print("CPW03_C2_FINAL errors=\(errors.joined(separator:","))")
    #expect(errors.isEmpty)
}

#endif

@Suite(.serialized) struct NativeHTTPListenerTests {
    @Test func nativeHTTPListenerJSONAndModernMethodFailures() async throws {
        let core = try await httpCore()
        try await withHTTP(core) { address,_ in
            let valid = try await curlHTTP(address,data:rpcHTTP())
            #expect(valid.exit == 0 && valid.status == 200)
            #expect(valid.headers.lowercased().contains("content-type: application/json"))
            #expect(try JSONParser().parseWithReport(Array(valid.body)).result.objectValue?["result"] != nil)
            for method in ["GET","DELETE","PUT"] {
                let result = try await curlHTTP(address,method:method)
                #expect(result.status == 405 && result.body.isEmpty && result.headers.contains("Allow: POST"))
            }
            let old = try await curlHTTP(address,data:rpcHTTP(method:"initialize"),headers:["Mcp-Method: initialize"])
            #expect(try old.status == 404 && codeHTTP(old) == -32601)
            let malformed = try await curlHTTP(address,data:Data([0xff]))
            #expect(try malformed.status == 400 && codeHTTP(malformed) == -32700)
        }
    }

    @Test func nativeHTTPHostOriginAndProxySpoofing() async throws {
        try await withHTTP(httpCore()) { address,_ in
            for header in ["Host: evil.example","Origin: https://evil.example","Origin: null","Origin: https://allowed.example/path","Origin: https://世界.example"] {
                let result = try await curlHTTP(address,data:rpcHTTP(),headers:[header,"Forwarded: host=localhost;proto=https","X-Forwarded-Host: localhost"])
                #expect(result.status == 403 && result.body.isEmpty)
            }
            let valid = try await curlHTTP(address,data:rpcHTTP(),headers:["Origin: https://allowed.example","X-Forwarded-Host: evil.example"])
            #expect(valid.status == 200)
        }
    }

    @Test func nativeHTTPHeaderMirrorsAndUnsupportedVersionHaveExactWireErrors() async throws {
        try await withHTTP(httpCore()) { address,_ in
            for header in ["Mcp-Method: resources/list","Mcp-Method: 世界","Mcp-Method:","MCP-Protocol-Version:","MCP-Protocol-Version: 2025-11-25"] {
                let result = try await curlHTTP(address,data:rpcHTTP(),headers:[header])
                #expect(try result.status == 400 && codeHTTP(result) == -32020)
            }
            let bytes = Data(String(decoding:rpcHTTP(),as:UTF8.self).replacingOccurrences(of:"2026-07-28",with:"2025-11-25").utf8)
            let unsupported = try await curlHTTP(address,data:bytes,headers:["MCP-Protocol-Version: 2025-11-25"])
            #expect(try unsupported.status == 400 && codeHTTP(unsupported) == -32022)
        }
    }

    @Test func nativeHTTPNestedCustomHeadersValidateBeforeEffects() async throws {
        let calls = Mutex(0)
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"header","inputSchema":{"type":"object","properties":{"nested":{"type":"object","properties":{"number":{"type":"integer","x-mcp-header":"Number"}}}}}}"#)) { _,_ in
            calls.withLock { $0 += 1 }; return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool])) { address,_ in
            let bytes = rpcHTTP(method:"tools/call",params:#""name":"header","arguments":{"nested":{"number":42}},"#)
            for field in ["Mcp-Param-Number: 41","Mcp-Param-Number:","Mcp-Param-Number: =?base64?!!!!?="] {
                let result = try await curlHTTP(address,data:bytes,headers:["Mcp-Method: tools/call","Mcp-Name: header",field])
                #expect(try result.status == 400 && codeHTTP(result) == -32020)
            }
            #expect(calls.withLock { $0 } == 0)
            let valid = try await curlHTTP(address,data:bytes,headers:["Mcp-Method: tools/call","Mcp-Name: header","mcp-param-number: 42.0"])
            #expect(valid.status == 200 && calls.withLock { $0 } == 1)
            let invalid = rpcHTTP(method:"tools/call",id:2,params:#""name":"header","arguments":{"nested":{"number":"42"}},"#)
            let result = try await curlHTTP(address,data:invalid,headers:["Mcp-Method: tools/call","Mcp-Name: header","Mcp-Param-Number: 42"])
            #expect(try result.status == 400 && codeHTTP(result) == -32602 && calls.withLock { $0 } == 1)
        }
    }

    @Test func nativeHTTPAdmissionBodyMediaAcceptAndNotificationBoundaries() async throws {
        try await withHTTP(httpCore(),maximumBody:512) { address,_ in
            for (headers,status) in [(["Content-Type: text/plain"],415),(["Accept: application/json"],406)] {
                let result = try await curlHTTP(address,data:rpcHTTP(),headers:headers); #expect(result.status == status)
            }
            let tooLarge = try await curlHTTP(address,data:Data(repeating:32,count:513))
            #expect(tooLarge.status == 413)
            let wrongRoute = try await curlHTTP(address,data:rpcHTTP(),path:"/other"); #expect(wrongRoute.status == 404)
            for notification in [#"{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":1}}"#,
                #"{"jsonrpc":"2.0","method":"notifications/cancelled","params":false}"#,
                #"{"jsonrpc":"2.0","method":"notifications/unknown"}"#] {
                let result = try await curlHTTP(address,data:Data(notification.utf8))
                #expect(result.status == 400 && result.body.isEmpty)
            }
        }
    }

    @Test func nativeHTTPRejectsTrailersBeforeProviderEffects() async throws {
        let calls = HTTPCallCounter()
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            calls.increment()
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool])) { address,_ in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            let body = rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#)
            let head = "POST /mcp HTTP/1.1\r\nHost: localhost\r\nAccept: application/json, text/event-stream\r\nContent-Type: application/json\r\nMCP-Protocol-Version: 2026-07-28\r\nMcp-Method: tools/call\r\nMcp-Name: wait\r\nTransfer-Encoding: chunked\r\n\r\n"
            var bytes = Data(head.utf8)
            bytes.append(Data("\(String(body.count,radix:16))\r\n".utf8)); bytes.append(body)
            bytes.append(Data("\r\n0\r\nMcp-Name: other\r\n\r\n".utf8))
            try socket.send(bytes)
            let response = try await socket.receive()
            #expect(!String(decoding:response,as:UTF8.self).contains("HTTP/1.1 200"))
            #expect(calls.count == 0)
        }
    }

    #if os(macOS) || os(iOS)
    @Test func ownedNIOTSListenerServesHTTPAndTLSAndJoins() async throws {
        let observed = Mutex(0)
        let factory: @Sendable () -> HTTPEventLoopOwner = { HTTPEventLoopOwner(testingTransportServices:()) }
        let observer: @Sendable (any NIOCore.Channel) -> Void = { channel in
            if NIOTSListenerBootstrap(validatingGroup:channel.eventLoop) != nil { observed.withLock { $0 += 1 } }
        }
        try await withHTTP(httpCore(),makeEventLoops:factory,observeBoundChannel:observer) { address,_ in
            let result = try await curlHTTP(address,data:rpcHTTP())
            #expect(result.exit == 0 && result.status == 200)
        }
        try await withHTTP(httpCore(),security:httpSecurity(),makeEventLoops:factory,observeBoundChannel:observer) { address,_ in
            let result = try await curlHTTP(address,method:"GET",path:"/.well-known/oauth-protected-resource/mcp")
            #expect(result.exit == 0 && result.status == 200)
        }
        #expect(observed.withLock { $0 } == 2)
    }
    #endif

    @Test func nativeTLSValidatesTrustAndServesProtectedMetadata() async throws {
        let calls = HTTPCallCounter()
        try await withHTTP(httpCore(),security:httpSecurity(calls)) { address,_ in
            #expect(address.tls)
            let badTrust = try await curlHTTP(address,method:"GET",path:"/.well-known/oauth-protected-resource/mcp",trust:false)
            #expect(badTrust.exit != 0 && badTrust.status == 0)
            let metadata = try await curlHTTP(address,method:"GET",path:"/.well-known/oauth-protected-resource/mcp")
            #expect(metadata.exit == 0 && metadata.status == 200 && calls.count == 0)
            let document = try JSONParser().parseWithReport(Array(metadata.body)).result
            #expect(document.objectValue?["resource"]?.stringValue == "https://localhost/mcp")
            #expect(document.objectValue?["bearer_methods_supported"]?.arrayValue?.first?.stringValue == "header")
            let wrongOrigin = try await curlHTTP(address,method:"GET",path:"/.well-known/oauth-protected-resource/mcp",headers:["Origin: https://evil.example"])
            #expect(wrongOrigin.status == 403)
        }
    }

    @Test func nativeTLSAuthorizationChallengesScopesAndCredentialRedaction() async throws {
        let calls = HTTPCallCounter()
        try await withHTTP(httpCore(),security:httpSecurity(calls)) { address,_ in
            let absent = try await curlHTTP(address,data:rpcHTTP())
            #expect(absent.status == 401 && absent.headers.contains("resource_metadata=\"https://localhost/.well-known/oauth-protected-resource/mcp\""))
            #expect(!absent.headers.contains("invalid_token"))
            for token in ["fail","issuer","audience","expired"] {
                let result = try await curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Bearer \(token)"])
                #expect(result.status == 401 && result.headers.contains("invalid_token") && result.body.isEmpty)
            }
            let denied = try await curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Bearer scope"])
            #expect(denied.status == 403 && denied.headers.contains("insufficient_scope") && denied.headers.contains("scope=\"read\""))
            let valid = try await curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Bearer sentinel-secret"])
            #expect(valid.status == 200 && !String(decoding:valid.body,as:UTF8.self).contains("sentinel-secret") && !valid.headers.contains("sentinel-secret"))
            let malformed = try await curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Basic secret"])
            #expect(malformed.status == 401 && malformed.body.isEmpty)
            #expect(calls.count == 6)
        }
    }

    @Test func nativeHTTPSSEProgressAndTerminalAreRequestScoped() async throws {
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"events","inputSchema":{"type":"object"}}"#)) { _,context in
            try await context.progress(try JSONNumber(parsing:"1",limits:.balanced),total:try JSONNumber(parsing:"2",limits:.balanced))
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool]),mode:.sse) { address,_ in
            var request = String(decoding:rpcHTTP(method:"tools/call",params:#""name":"events","arguments":{},"#),as:UTF8.self)
            request = request.replacingOccurrences(of:"\"io.modelcontextprotocol/clientCapabilities\":{}",with:"\"progressToken\":\"one\",\"io.modelcontextprotocol/clientCapabilities\":{}")
            let result = try await curlHTTP(address,data:Data(request.utf8),headers:["Mcp-Method: tools/call","Mcp-Name: events"])
            let body = String(decoding:result.body,as:UTF8.self)
            #expect(result.status == 200 && result.headers.lowercased().contains("text/event-stream") && result.headers.lowercased().contains("x-accel-buffering: no"))
            let events = body.components(separatedBy:"\n\n").filter { !$0.isEmpty }
            #expect(events.count == 2 && events.allSatisfy { $0.hasPrefix("data: ") })
            #expect(events.first?.contains("notifications/progress") == true && events.last?.contains("\"result\"") == true)
            #expect(!body.contains("id:") && !body.contains("event:") && !body.contains("notifications/cancelled"))
        }
    }

    @Test func nativeHTTPChunkFragmentsAndKeepAliveUseBoundedRawReader() async throws {
        try await withHTTP(httpCore()) { address,_ in
            let socket = try HTTPTestSocket(address)
            defer { socket.closeSocket() }
            try socket.request(rpcHTTP(),chunked:true)
            let first = try await socket.receive(until:"0\r\n\r\n")
            #expect(String(decoding:first,as:UTF8.self).contains("200 OK"))
            try socket.request(rpcHTTP(id:2),close:true)
            let second = try await socket.receive()
            #expect(String(decoding:second,as:UTF8.self).contains("200 OK"))
        }
    }

    @Test func nativeHTTPChunkedOverflowAndHeaderLimitsCloseAcceptedChannels() async throws {
        try await withHTTP(httpCore(),maximumBody:512) { address,_ in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            try socket.request(Data(repeating:32,count:513),chunked:true)
            let response = try await socket.receive()
            #expect(String(decoding:response,as:UTF8.self).contains("413"))
            let large = try HTTPTestSocket(address); defer { large.closeSocket() }
            try large.send(Data(("POST /mcp HTTP/1.1\r\nHost: localhost\r\nX-Large: "+String(repeating:"a",count:33_000)+"\r\nContent-Length: 0\r\n\r\n").utf8))
            let bounded = try await large.receive()
            #expect(String(decoding:bounded,as:UTF8.self).contains("400"))
        }
    }

    @Test func nativeHTTPStalledBodyHasFiniteTimeoutAndListenerSurvives() async throws {
        try await withHTTP(httpCore(),io:100) { address,_ in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            try socket.send(Data("POST /mcp HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nAccept: application/json, text/event-stream\r\nContent-Length: 100\r\n\r\n{".utf8))
            _ = try await socket.receive()
            let valid = try await curlHTTP(address,data:rpcHTTP()); #expect(valid.status == 200)
        }
    }

    @Test func nativeHTTPShutdownCancelsProviderAndClosesAcceptedSocket() async throws {
        let entered = HTTPCallCounter(),cancelled = HTTPCallCounter()
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.increment()
            do { try await Task.sleep(for:.seconds(60)) }
            catch { cancelled.increment(); throw error }
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool])) { address,transport in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            socket.constrainReceiveWindow()
            try socket.request(rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),method:"tools/call")
            try await waitHTTP { entered.count == 1 }
            await transport.shutdown()
            try await waitHTTP { cancelled.count == 1 }
            _ = try await socket.receive()
            await transport.shutdown()
        }
    }

    @Test func nativeHTTPPeerDisconnectCancelsWithoutProviderCompletion() async throws {
        do {
        let entered = HTTPCallCounter(),cancelled = HTTPCallCounter()
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.increment()
            do { try await Task.sleep(for:.seconds(60)) }
            catch { cancelled.increment(); throw error }
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool]),mode:.sse) { address,transport in
            let socket = try HTTPTestSocket(address)
            try socket.request(rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),method:"tools/call")
            try await waitHTTP { entered.count == 1 }
            socket.closeSocket()
            do { try await waitHTTP({ cancelled.count == 1 },milliseconds:1000) }
            catch { await transport.shutdown(); throw error }
            #expect(cancelled.count == 1)
        }
        }
    }

    @Test func nativeHTTPTaskStatusNotificationsUseOwnedListenStreams() async throws {
        let runtime = TaskRuntime(), allowSuccess = Mutex(false), allowFailure = Mutex(false)
        let success = runtime.tool(definition:try parseHTTP(#"{"name":"slow_success","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowSuccess.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            return try parseHTTP(#"{"resultType":"complete","content":[{"type":"text","text":"done"}]}"#)
        }
        let failure = runtime.tool(definition:try parseHTTP(#"{"name":"slow_failure","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowFailure.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            throw TaskFailure(code:-32603,message:"expected task failure")
        }
        let core = try await Server.make(info:parseHTTP(#"{"name":"http-task-test","version":"1"}"#),
            catalog:ServerCatalog(tools:[success,failure],extensions:[runtime.registration()]),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("http-task"),material:Data(repeating:5,count:32))],active:ScalarText("http-task"),clock:{1000}))
        let running = Task { try await runtime.run() }
        defer { allowSuccess.withLock { $0 = true }; allowFailure.withLock { $0 = true } }
        do {
            try await waitHTTP({ await runtime.isRunning },milliseconds:15000)
            try await withHTTP(core,io:15000) { address,transport in
                do {
                    func request(_ method:String,id:Int,fields:String) -> Data {
                        Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"\(method)\",\"params\":{\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{\"extensions\":{\"io.modelcontextprotocol/tasks\":{}}}}\(fields)}}".utf8)
                    }
                    func create(_ name:String,id:Int) async throws -> String {
                        let result = try await curlHTTP(address,data:request("tools/call",id:id,fields:",\"name\":\"\(name)\",\"arguments\":{}"),headers:["Mcp-Method: tools/call","Mcp-Name: \(name)"])
                        #expect(result.exit == 0 && result.status == 200)
                        let text = String(decoding:result.body,as:UTF8.self)
                        #expect(!text.contains("notifications/tasks"))
                        let json = try JSONParser().parseWithReport(Array(result.body)).result
                        return try #require(json.objectValue?["result"]?.objectValue?["taskId"]?.stringValue)
                    }
                    let good = try await create("slow_success",id:1), bad = try await create("slow_failure",id:2)
                    let a = try HTTPTestSocket(address), b = try HTTPTestSocket(address)
                    defer { a.closeSocket(); b.closeSocket() }
                    try a.request(request("subscriptions/listen",id:10,fields:",\"notifications\":{\"taskIds\":[\"\(good)\"]}"),method:"subscriptions/listen")
                    try b.request(request("subscriptions/listen",id:11,fields:",\"notifications\":{\"taskIds\":[\"\(bad)\"]}"),method:"subscriptions/listen")
                    let firstA = String(decoding:try await a.receive(until:"\"status\":\"working\""),as:UTF8.self)
                    let firstB = String(decoding:try await b.receive(until:"\"status\":\"working\""),as:UTF8.self)
                    for (text,selected,excluded) in [(firstA,good,bad),(firstB,bad,good)] {
                        #expect(text.contains("200 OK") && text.lowercased().contains("text/event-stream"))
                        let acknowledgement = try #require(text.range(of:"notifications/subscriptions/acknowledged"))
                        let event = try #require(text.range(of:"notifications/tasks"))
                        #expect(acknowledgement.lowerBound < event.lowerBound)
                        #expect(text.contains(selected) && !text.contains(excluded))
                    }
                    #expect(await core.activity.subscriptions == 2)
                    allowSuccess.withLock { $0 = true }
                    let completed = String(decoding:try await a.receive(until:"\"status\":\"completed\""),as:UTF8.self)
                    #expect(completed.contains("notifications/tasks") && completed.contains(good) && completed.contains("done") && !completed.contains(bad))
                    a.closeSocket()
                    try await waitHTTP({ await core.activity.subscriptions == 1 },milliseconds:5000)
                    allowFailure.withLock { $0 = true }
                    let failed = String(decoding:try await b.receive(until:"\"status\":\"failed\""),as:UTF8.self)
                    #expect(failed.contains("notifications/tasks") && failed.contains(bad) && failed.contains("expected task failure") && failed.contains("-32603") && !failed.contains(good))
                    await transport.shutdown()
                    let tail = String(decoding:try await b.receive(),as:UTF8.self)
                    let cancelled = try #require(tail.range(of:"notifications/cancelled"))
                    let complete = try #require(tail.range(of:"\"resultType\":\"complete\""))
                    #expect(cancelled.lowerBound < complete.lowerBound)
                } catch { await transport.shutdown(); throw error }
            }
            await runtime.shutdown(); try await running.value
            let activity = await core.activity
            #expect(activity.active == 0 && activity.queued == 0 && activity.requests == 0 && activity.inspections == 0 && activity.subscriptions == 0 && activity.bufferedBytes == 0 && activity.eventBytes == 0)
            #expect(!(await runtime.isRunning))
        } catch {
            allowSuccess.withLock { $0 = true }; allowFailure.withLock { $0 = true }
            await runtime.shutdown(); _ = await running.result
            throw error
        }
    }

    @Test func nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals() async throws {
        let runtime = TaskRuntime(), allowFirst = Mutex(false), allowSecond = Mutex(false), verifierCalls = HTTPCallCounter()
        let first = runtime.tool(definition:try parseHTTP(#"{"name":"first_task","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowFirst.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            return try parseHTTP(#"{"resultType":"complete","content":[{"type":"text","text":"first complete"}]}"#)
        }
        let second = runtime.tool(definition:try parseHTTP(#"{"name":"second_task","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowSecond.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            throw TaskFailure(code:-32603,message:"second failed")
        }
        let core = try await Server.make(info:parseHTTP(#"{"name":"https-task-test","version":"1"}"#),
            catalog:ServerCatalog(tools:[first,second],extensions:[runtime.registration()]),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("https-task"),material:Data(repeating:5,count:32))],active:ScalarText("https-task"),clock:{1000}))
        let running = Task { try await runtime.run() }
        defer { allowFirst.withLock { $0 = true }; allowSecond.withLock { $0 = true } }
        do {
            try await waitHTTP({ await runtime.isRunning },milliseconds:15000)
            try await withHTTP(core,security:httpSecurity(verifierCalls),io:15000) { address,transport in
                do {
                    #expect(address.tls)
                    func request(_ method:String,id:Int,fields:String) -> Data {
                        Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"\(method)\",\"params\":{\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{\"extensions\":{\"io.modelcontextprotocol/tasks\":{}}}}\(fields)}}".utf8)
                    }
                    func create(_ name:String,token:String,id:Int) async throws -> String {
                        let result = try await curlHTTP(address,data:request("tools/call",id:id,fields:",\"name\":\"\(name)\",\"arguments\":{}"),headers:["Mcp-Method: tools/call","Mcp-Name: \(name)","Authorization: Bearer \(token)"])
                        #expect(result.exit == 0 && result.status == 200)
                        #expect(!String(decoding:result.body,as:UTF8.self).contains("notifications/tasks"))
                        let json = try JSONParser().parseWithReport(Array(result.body)).result
                        return try #require(json.objectValue?["result"]?.objectValue?["taskId"]?.stringValue)
                    }
                    let denied = try await curlHTTP(address,data:rpcHTTP())
                    #expect(denied.exit == 0 && denied.status == 401)
                    let aID = try await create("first_task",token:"good",id:1)
                    let bID = try await create("second_task",token:"second",id:2)
                    let fields = ",\"notifications\":{\"taskIds\":[\"\(aID)\",\"\(bID)\"]}"
                    let a = try HTTPStreamingCurl(address,body:request("subscriptions/listen",id:10,fields:fields),token:"good")
                    defer { a.stop() }
                    let b = try HTTPStreamingCurl(address,body:request("subscriptions/listen",id:11,fields:fields),token:"second")
                    defer { b.stop() }
                    try await waitHTTP({ a.text.contains("\"status\":\"working\"") && a.text.hasSuffix("\n\n") && b.text.contains("\"status\":\"working\"") && b.text.hasSuffix("\n\n") },milliseconds:15000)
                    for (stream,own,other) in [(a,aID,bID),(b,bID,aID)] {
                        let text = stream.text
                        #expect(text.contains("200 OK") && text.lowercased().contains("text/event-stream"))
                        let acknowledgement = try #require(text.range(of:"notifications/subscriptions/acknowledged"))
                        let event = try #require(text.range(of:"notifications/tasks"))
                        #expect(acknowledgement.lowerBound < event.lowerBound)
                        #expect(text.contains(own) && !text.contains(other))
                        let frames = try stream.frames()
                        let ack = try #require(frames.first)
                        #expect(ack["method"]?.stringValue == "notifications/subscriptions/acknowledged")
                        let accepted = ack["params"]?.objectValue?["notifications"]?.objectValue?["taskIds"]?.arrayValue?.compactMap(\.stringValue) ?? []
                        #expect(accepted == [own])
                        let events = frames.filter { $0["method"]?.stringValue == "notifications/tasks" }
                        let working = try #require(events.first?["params"]?.objectValue)
                        #expect(working["taskId"]?.stringValue == own && working["status"]?.stringValue == "working")
                    }
                    #expect(verifierCalls.count >= 4)
                    #expect(await core.activity.subscriptions == 2)
                    allowFirst.withLock { $0 = true }
                    try await waitHTTP({ a.text.contains("\"status\":\"completed\"") && a.text.hasSuffix("\n\n") },milliseconds:15000)
                    #expect(a.text.contains(aID) && a.text.contains("first complete") && !a.text.contains(bID))
                    let completeTask = try #require(try a.frames().last { $0["method"]?.stringValue == "notifications/tasks" }?["params"]?.objectValue)
                    #expect(completeTask["taskId"]?.stringValue == aID && completeTask["status"]?.stringValue == "completed")
                    #expect(completeTask["result"]?.objectValue?["content"]?.arrayValue?.first?.objectValue?["text"]?.stringValue == "first complete")
                    let stopStarted = ContinuousClock.now
                    a.observeStopSignal("beforeStop")
                    a.stop()
                    a.observeStopSignal("afterStop")
                    do {
                        try await waitHTTP({ if !a.finished { return false }; return await core.activity.subscriptions == 1 },milliseconds:15000)
                        #if os(Linux)
                        // A natural curl timeout or another exit must not satisfy the stop witness.
                        print("HTTPS_STREAM_EXIT reason=\(a.terminationReason.rawValue) exit=\(a.exit)")
                        #expect(a.terminationReason == .uncaughtSignal && a.exit == SIGTERM)
                        #endif
                        let state = await transport.activity
                        print("HTTPS_STREAM_STOP joined elapsed=\(stopStarted.duration(to:.now)) childRunning=\(a.processRunning) stdoutEOF=\(a.ended) subscriptions=\(await core.activity.subscriptions) requests=\(state.requests) connections=\(state.connections)")
                    } catch {
                        let state = await transport.activity
                        a.observeStopSignal("waitFailed")
                        print("HTTPS_STREAM_STOP waitFailed elapsed=\(stopStarted.duration(to:.now)) childRunning=\(a.processRunning) stdoutEOF=\(a.ended) subscriptions=\(await core.activity.subscriptions) requests=\(state.requests) connections=\(state.connections) error=\(error)")
                        throw error
                    }
                    allowSecond.withLock { $0 = true }
                    try await waitHTTP({ b.text.contains("\"status\":\"failed\"") && b.text.hasSuffix("\n\n") },milliseconds:15000)
                    #expect(b.text.contains(bID) && b.text.contains("second failed") && b.text.contains("-32603") && !b.text.contains(aID))
                    let failedTask = try #require(try b.frames().last { $0["method"]?.stringValue == "notifications/tasks" }?["params"]?.objectValue)
                    #expect(failedTask["taskId"]?.stringValue == bID && failedTask["status"]?.stringValue == "failed")
                    #expect(failedTask["error"]?.objectValue?["message"]?.stringValue == "second failed")
                    #expect(try failedTask["error"]?.objectValue?["code"]?.numberValue?.integer(as:Int.self,limits:.balanced) == -32603)
                    await transport.shutdown()
                    try await waitHTTP({ b.finished },milliseconds:15000)
                    try await waitHTTP({ let activity = await transport.activity; return activity.connections == 0 && activity.requests == 0 },milliseconds:15000)
                    let tail = b.text
                    let cancelled = try #require(tail.range(of:"notifications/cancelled"))
                    let complete = try #require(tail.range(of:"\"resultType\":\"complete\""))
                    #expect(cancelled.lowerBound < complete.lowerBound && b.exit == 0)
                } catch { await transport.shutdown(); throw error }
            }
            await runtime.shutdown(); try await running.value
            let activity = await core.activity
            #expect(activity.active == 0 && activity.queued == 0 && activity.requests == 0 && activity.inspections == 0 && activity.subscriptions == 0 && activity.bufferedBytes == 0 && activity.eventBytes == 0)
            #expect(!(await runtime.isRunning))
        } catch {
            allowFirst.withLock { $0 = true }; allowSecond.withLock { $0 = true }
            await runtime.shutdown(); _ = await running.result
            throw error
        }
    }

    @Test func nativeHTTPRegularShutdownDoesNotLogAcceptCancellation() async throws {
        let capture = HTTPLogCapture()
        let logger = Logger(label:"http-shutdown-test",factory:{ _ in HTTPLogHandler(capture:capture) })
        let core = try await httpCore()
        let configuration = try HTTPTransport.Configuration(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100)
        let transport = try HTTPTransport(server:core,configuration:configuration,makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ _ in },listenerLogger:logger)
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        async let run:Void = runHTTP(transport,ready:ready.continuation)
        var iterator = ready.stream.makeAsyncIterator()
        _ = try #require(await iterator.next())
        await transport.shutdown(); try await run
        let entries = capture.entries.withLock { $0 }
        #expect(entries.contains { $0.message.contains("Server started and listening") })
        #expect(!entries.contains { $0.level >= .error && $0.message.contains("Waiting on child channel: CancellationError") })
        #expect(!entries.contains { $0.level >= .error })
        #expect(await transport.activity.connections == 0)
        #expect(await transport.activity.requests == 0)
    }

    @Test(arguments:[false,true]) func nativeHTTPShutdownWithPartialInputIsBounded(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        try await withHTTP(httpCore(),security:security,io:120000,drain:100) { address,transport in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            if tls { try socket.send(Data([0x16,0x03,0x03])) }
            else { try socket.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8)) }
            try await waitHTTP { await transport.activity.connections == 1 }
            let start = ContinuousClock.now
            await transport.shutdown()
            try await waitHTTP({ await transport.activity.connections == 0 },milliseconds:2000)
            #expect(ContinuousClock.now < start.advanced(by:.seconds(2)))
        }
    }

    @Test func shutdownBeforeRunIsAnObservedNoOp() async throws {
        let core = try await httpCore()
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100))
        await transport.shutdown()
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let running = Task { try await transport.run { ready.continuation.yield($0) } }
        var iterator = ready.stream.makeAsyncIterator()
        let address = try #require(await iterator.next())
        let response = try await curlHTTP(address,data:rpcHTTP())
        #expect(response.exit == 0 && response.status == 200)
        await transport.shutdown(); try await running.value
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }

    @Test func shutdownDuringReadinessCancelsCallbackAndJoinsListener() async throws {
        let core = try await httpCore(), entered = Mutex(false), cancelled = Mutex(false)
        let bound = Mutex<(any NIOCore.Channel)?>(nil)
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ channel in bound.withLock { $0 = channel } })
        let running = Task { try await transport.run { _ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(60)) }
            catch { cancelled.withLock { $0 = true }; throw error }
        } }
        try await waitHTTP { entered.withLock { $0 } }
        await transport.shutdown(); try await running.value
        let channel = try #require(bound.withLock { $0 })
        try await channel.closeFuture.get()
        #expect(!channel.isActive && cancelled.withLock { $0 })
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }

    #if os(macOS) || os(iOS)
    @Test func shutdownRequestedDuringListenerStartupJoinsOwnedResources() async throws {
        let core = try await httpCore(), factoryEntered = Mutex(false), requested = Mutex(false), stopped = Mutex(false)
        let bound = Mutex<(any NIOCore.Channel)?>(nil), gate = DispatchSemaphore(value:0)
        let owner = HTTPEventLoopOwner(testingTransportServices:())
        defer { gate.signal() }
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100),makeEventLoops:{ factoryEntered.withLock { $0 = true }; gate.wait(); return owner },observeBoundChannel:{ channel in bound.withLock { $0 = channel } })
        let running = Task { try await transport.run { _ in } }
        try await waitHTTP { factoryEntered.withLock { $0 } }
        let stopper = Task { requested.withLock { $0 = true }; await transport.shutdown(); stopped.withLock { $0 = true } }
        try await waitHTTP { requested.withLock { $0 } }
        try await Task.sleep(for:.milliseconds(50))
        #expect(!stopped.withLock { $0 })
        gate.signal(); await stopper.value
        let result = await running.result
        if let channel = bound.withLock({ $0 }) { try await channel.closeFuture.get(); #expect(!channel.isActive) }
        let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
        do { _ = try await afterShutdown.futureResult.get(); Issue.record("Owned event loop remained active after startup shutdown") }
        catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected event loop shutdown result: \(error)") } }
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
        switch result {
        case .success: print("STARTUP_SHUTDOWN run=success")
        case .failure(let error): throw error
        }
    }

    @Test func parentCancellationDuringReadinessJoinsOwnedResources() async throws {
        let core = try await httpCore(), entered = Mutex(false), cancelled = Mutex(false)
        let bound = Mutex<(any NIOCore.Channel)?>(nil), owner = HTTPEventLoopOwner(testingTransportServices:())
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100),makeEventLoops:{ owner },observeBoundChannel:{ channel in bound.withLock { $0 = channel } })
        let running = Task { try await transport.run { _ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(60)) }
            catch { cancelled.withLock { $0 = true }; throw error }
        } }
        try await waitHTTP { entered.withLock { $0 } }
        running.cancel()
        do { try await running.value; Issue.record("Parent cancellation unexpectedly returned success") }
        catch is CancellationError { print("READINESS_PARENT_CANCELLATION run=CancellationError") }
        catch { throw error }
        let channel = try #require(bound.withLock { $0 }); try await channel.closeFuture.get()
        #expect(!channel.isActive && cancelled.withLock { $0 })
        let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
        do { _ = try await afterShutdown.futureResult.get(); Issue.record("Owned event loop remained active after parent cancellation") }
        catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected event loop shutdown result: \(error)") } }
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }

    // Inject two real errors without changing the owner or transport: a group
    // already shut down cannot bind, and its second owned shutdown also fails.
    @Test func preclosedOwnedLoopPreservesOperationAndCleanupErrors() async throws {
        let owner = HTTPEventLoopOwner(testingTransportServices:())
        try await owner.shutdown()
        let core = try await httpCore()
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP)),makeEventLoops:{ owner },observeBoundChannel:{ _ in })
        do {
            try await transport.run { _ in Issue.record("A preclosed loop unexpectedly became ready") }
            Issue.record("Expected both listener operation and owned-loop cleanup to fail")
        } catch let failure as HTTPEventLoopCleanupFailure {
            print("DUAL_FAILURE operation=\(failure.operationError) cleanup=\(failure.shutdownError)")
            #expect(failure.operationError is EventLoopError)
            if case EventLoopError.shutdown = failure.shutdownError {} else { Issue.record("Unexpected cleanup failure: \(failure.shutdownError)") }
        } catch { Issue.record("Combined errors were not preserved: \(error)") }
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
        let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
        do { _ = try await afterShutdown.futureResult.get(); Issue.record("Preclosed event loop accepted work") }
        catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected closed loop result: \(error)") } }
    }

    #if DEBUG
    @Test func readinessAndPostShutdownSentinelsRemainDistinct() async throws {
        enum ReadinessFailure:Error,Equatable { case sentinel }
        enum CleanupFailure:Error,Equatable { case sentinel }
        let core = try await httpCore(), bound = Mutex<(any NIOCore.Channel)?>(nil), slot = Mutex<HTTPChannelTracker?>(nil)
        let configuration = try HTTPTransport.Configuration(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP))
        let owner = HTTPEventLoopOwner(testingTransportServices:(),afterOwnedShutdownForTest:{ throw CleanupFailure.sentinel })
        let transport:HTTPTransport
        do {
            transport = try HTTPTransport(server:core,configuration:configuration,makeEventLoops:{ owner },observeBoundChannel:{ channel in bound.withLock { $0 = channel } },makeChannelTracker:{ limit in
                let tracker = HTTPChannelTracker(limit:limit); slot.withLock { $0 = tracker }; return tracker
            })
        } catch {
            let original = error
            do { try await owner.shutdown() }
            catch { Issue.record("Owned event-loop cleanup also failed: \(error)") }
            throw original
        }
        do {
            try await transport.run { _ in throw ReadinessFailure.sentinel }
            Issue.record("Expected distinct readiness and cleanup errors")
        } catch let failure as HTTPEventLoopCleanupFailure {
            #expect(failure.operationError as? ReadinessFailure == .sentinel)
            #expect(failure.shutdownError as? CleanupFailure == .sentinel)
            print("DISTINCT_DUAL_FAILURE operation=ReadinessFailure.sentinel cleanup=CleanupFailure.sentinel injection=after_real_shutdown")
        } catch { Issue.record("Combined errors were not preserved: \(error)") }
        let channel = try #require(bound.withLock { $0 }); try await channel.closeFuture.get(); #expect(!channel.isActive)
        let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
        do { _ = try await afterShutdown.futureResult.get(); Issue.record("Owned loop accepted work after actual shutdown") }
        catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected loop state: \(error)") } }
        let tracker = try #require(slot.withLock { $0 }), snap = tracker.testSnapshot
        let io = await transport.activity, activity = await core.activity
        #expect(snap.reservations.isEmpty && snap.watchers == 0)
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
        print("DISTINCT_DUAL_CLEANUP listener=closed loop=closed reservations=\(snap.reservations.count) watchers=\(snap.watchers) logical=\(io.connections)")
    }
    #endif

    @Test func readinessFailurePropagatesAndShutsOwnedEventLoop() async throws {
        enum ReadinessFailure:Error { case sentinel }
        let core = try await httpCore(), bound = Mutex<(any NIOCore.Channel)?>(nil)
        let owner = HTTPEventLoopOwner(testingTransportServices:())
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:100),makeEventLoops:{ owner },observeBoundChannel:{ channel in bound.withLock { $0 = channel } })
        await #expect(throws:ReadinessFailure.self) { try await transport.run { _ in throw ReadinessFailure.sentinel } }
        let channel = try #require(bound.withLock { $0 })
        try await channel.closeFuture.get()
        #expect(!channel.isActive)
        let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
        do { _ = try await afterShutdown.futureResult.get(); Issue.record("Owned event loop accepted a scheduled task after shutdown") }
        catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected event loop shutdown result: \(error)") } }
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }
    #endif

    @Test func cooperativeRequestFinishesDuringDrainBeforeRunJoins() async throws {
        let entered = Mutex(false), cancelled = Mutex(false), returned = Mutex(false), joined = Mutex(false)
        let gate = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1))
        defer { gate.continuation.finish() }
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            var iterator = gate.stream.makeAsyncIterator(); _ = await iterator.next()
            do { try Task.checkCancellation() } catch { cancelled.withLock { $0 = true }; throw error }
            returned.withLock { $0 = true }
            return try parseHTTP(#"{"resultType":"complete","content":[{"type":"text","text":"drained"}]}"#)
        }
        let core = try await httpCore(tools:[tool])
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:1500))
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let running = Task { try await transport.run { ready.continuation.yield($0) }; joined.withLock { $0 = true } }
        var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
        let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
        try socket.request(rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),method:"tools/call")
        try await waitHTTP { entered.withLock { $0 } }
        await transport.shutdown()
        try await Task.sleep(for:.milliseconds(50))
        #expect(!joined.withLock { $0 } && !cancelled.withLock { $0 })
        gate.continuation.yield(()); gate.continuation.finish()
        try await running.value
        let response = String(decoding:try await socket.receive(),as:UTF8.self)
        #expect(response.contains("drained") && returned.withLock { $0 } && !cancelled.withLock { $0 } && joined.withLock { $0 })
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0 && activity.bufferedBytes == 0)
    }

    @Test func drainDeadlineClosesPeerCancelsProviderAndJoinsRun() async throws {
        let entered = Mutex(false), cancelled = Mutex(false), joined = Mutex(false)
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.withLock { $0 = true }
            do { try await Task.sleep(for:.seconds(60)) } catch { cancelled.withLock { $0 = true }; throw error }
            throw CoreFailure.invalidState
        }
        let core = try await httpCore(tools:[tool])
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),drainMilliseconds:150))
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let running = Task { try await transport.run { ready.continuation.yield($0) }; joined.withLock { $0 = true } }
        var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
        let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
        try socket.request(rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),method:"tools/call")
        try await waitHTTP { entered.withLock { $0 } }
        let start = ContinuousClock.now
        await transport.shutdown(); try await running.value
        let elapsed = start.duration(to:ContinuousClock.now)
        _ = try await socket.receive(); #expect(try await socket.receive().isEmpty)
        #expect(cancelled.withLock { $0 } && joined.withLock { $0 })
        #expect(elapsed >= .milliseconds(100) && elapsed < .seconds(3))
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0 && activity.bufferedBytes == 0)
    }

    @Test func tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen() async throws {
        let core = try await httpCore()
        try await withHTTP(core,security:httpSecurity(),io:15000,drain:100) { address,transport in
            do {
                let request = rpcHTTP(method:"subscriptions/listen",id:70,params:#""notifications":{"toolsListChanged":true},"#)
                let stream = try HTTPStreamingCurl(address,body:request,token:"good")
                defer { stream.stop() }
                try await waitHTTP({ stream.text.contains("notifications/subscriptions/acknowledged") },milliseconds:15000)
                #expect(!stream.finished)
                #expect(await core.activity.subscriptions == 1)
                print("OVERLAP_WITNESS background_https=active lifecycle_tls=starting")
                #if CPW03_D5_TLS_DIAGNOSTIC
                do { try await NativeLifecycleHTTP().boundReadinessClosesAcceptedSubscriptionChannelsAndListener(tls:true) }
                catch {
                    print("D5_OVERLAP terminal=error background_active=\(!stream.finished) subscriptions=\(await core.activity.subscriptions)")
                    throw error
                }
                print("D5_OVERLAP terminal=success background_active=\(!stream.finished) subscriptions=\(await core.activity.subscriptions)")
                #else
                try await NativeLifecycleHTTP().boundReadinessClosesAcceptedSubscriptionChannelsAndListener(tls:true)
                #endif
                #expect(!stream.finished)
                #expect(await core.activity.subscriptions == 1)
                await transport.shutdown()
                try await waitHTTP({ stream.finished },milliseconds:15000)
                #expect(stream.exit == 0 && stream.text.contains("notifications/cancelled") && stream.text.contains("\"resultType\":\"complete\""))
            } catch { await transport.shutdown(); throw error }
        }
        #expect(await core.activity.subscriptions == 0)
    }

    @Test(arguments:[false,true]) func connectionsRacingWithShutdownReleaseOwners(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        let core = try await httpCore(), ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,connections:8,ioMilliseconds:120000,drainMilliseconds:100))
        let running = Task { try await transport.run { ready.continuation.yield($0) } }
        var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
        let peers = try (0..<6).map { _ in try HTTPTestSocket(address) }
        defer { for peer in peers { peer.closeSocket() } }
        try await waitHTTP { await transport.activity.connections == 6 }
        let go = Mutex(false), waiting = Mutex(0), completed = Mutex(0), closed = Mutex(0)
        let racers:[Task<Void,any Error>] = peers.map { socket in Task {
            waiting.withLock { $0 += 1 }
            while !go.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(1)) }
            do {
                if tls { try socket.send(Data([0x16,0x03,0x03])) } else { try socket.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8)) }
                _ = try await socket.receive()
                completed.withLock { $0 += 1 }
            } catch let error as POSIXError {
                #expect([POSIXErrorCode.ECONNRESET,.EPIPE,.EIO,.ECONNABORTED].contains(error.code))
                closed.withLock { $0 += 1 }
            }
        } }
        try await waitHTTP { waiting.withLock { $0 } == 6 }
        let start = ContinuousClock.now
        go.withLock { $0 = true }; await transport.shutdown(); try await running.value
        for racer in racers { try await racer.value }
        #expect(start.duration(to:ContinuousClock.now) < .seconds(3))
        #expect(completed.withLock { $0 } + closed.withLock { $0 } == 6)
        print("SHUTDOWN_ACCEPT_RACE tls=\(tls) reserved=6 eof=\(completed.withLock { $0 }) closed=\(closed.withLock { $0 })")
        let io = await transport.activity, activity = await core.activity
        #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }

    #if DEBUG
    @Test(arguments:[false,true]) func registryAccountsNormalStopAdmissionAndFinalJoin(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        let core = try await httpCore(), slot = Mutex<HTTPChannelTracker?>(nil), stopEntered = Mutex(false), stopTimedOut = Mutex(false)
        let releaseStop = DispatchSemaphore(value:0)
        defer { releaseStop.signal() }
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,connections:2,ioMilliseconds:120000,drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ _ in },makeChannelTracker:{ limit in
            let tracker = HTTPChannelTracker(limit:limit,afterStop:{ stopEntered.withLock { $0 = true }; if releaseStop.wait(timeout:.now() + .seconds(5)) == .timedOut { stopTimedOut.withLock { $0 = true } } })
            slot.withLock { $0 = tracker }; return tracker
        })
        let ready = Mutex<HTTPTransport.Address?>(nil)
        let running = Task { try await transport.run { address in ready.withLock { $0 = address } } }
        do {
            try await waitHTTP { ready.withLock { $0 != nil } }
            let address = try #require(ready.withLock { $0 })
            let tracker = try #require(slot.withLock { $0 })
            let first = try HTTPTestSocket(address); defer { first.closeSocket() }
            try await waitHTTP { let io = await transport.activity; return tracker.testSnapshot.reservations.count == 1 && io.connections == 1 }
            let firstID = try #require(tracker.testSnapshot.reservations.first)
            #expect(tracker.testSnapshot.inserted == 1 && tracker.testSnapshot.removed == 0)
            first.closeSocket()
            try await waitHTTP { let io = await transport.activity; return tracker.testSnapshot.reservations.isEmpty && io.connections == 0 }
            #expect(tracker.testSnapshot.removed == 1 && !tracker.testSnapshot.reservations.contains(firstID))
            let retained = try HTTPTestSocket(address); defer { retained.closeSocket() }
            try await waitHTTP { let io = await transport.activity; return tracker.testSnapshot.reservations.count == 1 && io.connections == 1 }
            let retainedID = try #require(tracker.testSnapshot.reservations.first)
            await transport.shutdown(); try await waitHTTP { stopEntered.withLock { $0 } }
            let stopped = tracker.testSnapshot
            #expect(!stopTimedOut.withLock { $0 })
            #expect(stopped.stopping && stopped.reservations == [retainedID] && stopped.inserted == 2)
            let rejected = try HTTPTestSocket(address); defer { rejected.closeSocket() }
            try await waitHTTP { tracker.testSnapshot.rejectedAfterStop == 1 }
            do { #expect(try await rejected.receive().isEmpty) }
            catch let error as POSIXError { #expect(error.code == .ECONNRESET) }
            #expect(tracker.testSnapshot.reservations == [retainedID] && tracker.testSnapshot.inserted == 2)
            releaseStop.signal(); try await running.value
            let joined = tracker.testSnapshot, io = await transport.activity, activity = await core.activity
            #expect(!stopTimedOut.withLock { $0 })
            #expect(joined.stopping && joined.reservations.isEmpty && joined.watchers == 0)
            #expect(joined.inserted == 2 && joined.removed == 2 && joined.rejectedAfterStop == 1)
            #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
            print("REGISTRY_JOIN tls=\(tls) inserted=\(joined.inserted) removed=\(joined.removed) stoppedRejects=\(joined.rejectedAfterStop) reservations=\(joined.reservations.count) watchers=\(joined.watchers) logical=\(io.connections)")
        } catch {
            let original = error
            releaseStop.signal(); await transport.shutdown()
            if case .failure(let cleanup) = await running.result { Issue.record("Listener cleanup also failed: \(cleanup)") }
            throw original
        }
    }

    @Test(arguments:[false,true]) func registryFailedChildSetupReleasesReservation(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        let core = try await httpCore(), slot = Mutex<HTTPChannelTracker?>(nil)
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,connections:2,drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ _ in },makeChannelTracker:{ limit in
            let tracker = HTTPChannelTracker(limit:limit,failSetupForTest:true)
            slot.withLock { $0 = tracker }; return tracker
        })
        let ready = Mutex<HTTPTransport.Address?>(nil)
        let running = Task { try await transport.run { address in ready.withLock { $0 = address } } }
        do {
            try await waitHTTP { ready.withLock { $0 != nil } }
            let address = try #require(ready.withLock { $0 })
            let tracker = try #require(slot.withLock { $0 }), socket = try HTTPTestSocket(address)
            defer { socket.closeSocket() }
            do { #expect(try await socket.receive().isEmpty) }
            catch let error as POSIXError { #expect(error.code == .ECONNRESET) }
            try await waitHTTP { let snap = tracker.testSnapshot; return snap.failedSetups == 1 && snap.removed == 1 }
            let failed = tracker.testSnapshot
            #expect(failed.inserted == 1 && failed.reservations.isEmpty && failed.failedSetups == 1)
            await transport.shutdown(); try await running.value
            let joined = tracker.testSnapshot, io = await transport.activity, activity = await core.activity
            #expect(joined.stopping && joined.reservations.isEmpty && joined.watchers == 0)
            #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
            print("REGISTRY_SETUP_FAILURE tls=\(tls) inserted=\(joined.inserted) removed=\(joined.removed) failures=\(joined.failedSetups) reservations=\(joined.reservations.count) watchers=\(joined.watchers) logical=\(io.connections)")
        } catch {
            let original = error
            await transport.shutdown()
            if case .failure(let cleanup) = await running.result { Issue.record("Listener cleanup also failed: \(cleanup)") }
            throw original
        }
    }

    @Test func registryInsertCloseInterleavingRemovesAlreadyClosedChannel() async throws {
        let core = try await httpCore(), entered = Mutex(false), insertTimedOut = Mutex(false), releaseInsert = DispatchSemaphore(value:0)
        defer { releaseInsert.signal() }
        try await withHTTP(core) { address,_ in
            let channel = try await ClientBootstrap(group:MultiThreadedEventLoopGroup.singleton).connect(host:address.host,port:address.port).get()
            let tracker = HTTPChannelTracker(limit:1,afterInsert:{ _ in
                entered.withLock { $0 = true }
                if releaseInsert.wait(timeout:.now() + .seconds(5)) == .timedOut { insertTimedOut.withLock { $0 = true } }
            })
            let insertion = Task.detached { tracker.insert(channel) }
            do {
                try await waitHTTP { entered.withLock { $0 } }
                let before = tracker.testSnapshot, id = try #require(before.reservations.first)
                #expect(before.inserted == 1 && before.reservations.count == 1 && !before.stopping)
                tracker.closeAll(); try await channel.closeFuture.get()
                let held = tracker.testSnapshot
                #expect(!insertTimedOut.withLock { $0 })
                #expect(held.stopping && held.reservations == [id] && held.removed == 0)
                #expect(!tracker.insert(channel) && tracker.testSnapshot.rejectedAfterStop == 1)
                releaseInsert.signal(); #expect(await insertion.value)
                try await waitHTTP { tracker.testSnapshot.reservations.isEmpty }
                let final = tracker.testSnapshot
                #expect(!insertTimedOut.withLock { $0 })
                #expect(final.inserted == 1 && final.removed == 1 && final.watchers == 0)
                print("REGISTRY_INSERT_CLOSE inserted=\(final.inserted) removed=\(final.removed) stoppedRejects=\(final.rejectedAfterStop) reservations=\(final.reservations.count)")
            } catch {
                let original = error
                releaseInsert.signal(); channel.close(promise:nil)
                do { try await channel.closeFuture.get() }
                catch { Issue.record("Channel cleanup also failed: \(error)") }
                _ = await insertion.value
                throw original
            }
        }
    }
    #endif

    @Test(arguments:[false,true]) func physicalAcceptedChannelsCloseAfterSaturationAndShutdown(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        let core = try await httpCore(), probe = HTTPAcceptedChannelProbe(), installed = Mutex<Int>(0)
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,connections:2,ioMilliseconds:120000,drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ channel in
            channel.pipeline.addHandler(probe,position:.first).whenComplete { result in
                installed.withLock { value in if case .success = result { value = 1 } else { value = -1 } }
            }
        })
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let running = Task { try await transport.run { ready.continuation.yield($0) } }
        do {
            var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
            try await waitHTTP { installed.withLock { $0 != 0 } }; #expect(installed.withLock { $0 } == 1)
            let first = try HTTPTestSocket(address), second = try HTTPTestSocket(address)
            defer { first.closeSocket(); second.closeSocket() }
            try await waitHTTP { await transport.activity.connections == 2 }
            let rejected = try HTTPTestSocket(address); defer { rejected.closeSocket() }
            do { #expect(try await rejected.receive().isEmpty) }
            catch let error as POSIXError { #expect(error.code == .ECONNRESET) }
            first.closeSocket(); try await waitHTTP { await transport.activity.connections == 1 }
            let replacement = try HTTPTestSocket(address); defer { replacement.closeSocket() }
            try await waitHTTP { await transport.activity.connections == 2 }
            await transport.shutdown(); try await running.value
            let observed = probe.state.withLock { $0.channels }
            #expect(observed.count >= 3)
            for channel in observed { try await channel.closeFuture.get(); #expect(!channel.isActive) }
            try await waitHTTP { probe.state.withLock { $0.completed == observed.count } }
            let counts = probe.state.withLock { ($0.channels.count,$0.completed,$0.failures) }
            #expect(counts.0 == counts.1 && counts.2 == 0)
            let io = await transport.activity, activity = await core.activity
            #expect(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
            print("PHYSICAL_CHANNEL_RECEIPT tls=\(tls) accepted=\(counts.0) closed=\(counts.1) closeErrors=\(counts.2) logical=\(io.connections)")
        } catch { await transport.shutdown(); _ = await running.result; throw error }
    }

    @Test(arguments:[false,true]) func saturatedChannelsRecoverAndCloseOnJoinedShutdown(tls:Bool) async throws {
        let security:HTTPTransport.Security = tls ? try await httpSecurity() : .loopbackDevelopment(anonymousHTTP)
        let core = try await httpCore(), bound = Mutex<(any NIOCore.Channel)?>(nil)
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:security,connections:2,ioMilliseconds:120000,drainMilliseconds:100),makeEventLoops:{ HTTPEventLoopOwner() },observeBoundChannel:{ channel in bound.withLock { $0 = channel } })
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let running = Task { try await transport.run { ready.continuation.yield($0) } }
        var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
        let first = try HTTPTestSocket(address), second = try HTTPTestSocket(address)
        defer { first.closeSocket(); second.closeSocket() }
        if tls { try first.send(Data([0x16,0x03,0x03])); try second.send(Data([0x16,0x03,0x03])) }
        else { try first.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8)); try second.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8)) }
        try await waitHTTP { await transport.activity.connections == 2 }
        let rejected = try HTTPTestSocket(address); defer { rejected.closeSocket() }
        do { #expect(try await rejected.receive().isEmpty) }
        catch let error as POSIXError { #expect(error.code == .ECONNRESET) }
        #expect(await transport.activity.connections == 2)
        first.closeSocket(); try await waitHTTP { await transport.activity.connections == 1 }
        let replacement = try HTTPTestSocket(address); defer { replacement.closeSocket() }
        if tls { try replacement.send(Data([0x16,0x03,0x03])) } else { try replacement.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8)) }
        try await waitHTTP { await transport.activity.connections == 2 }
        let start = ContinuousClock.now
        await transport.shutdown(); try await running.value
        #expect(start.duration(to:ContinuousClock.now) < .seconds(3))
        for socket in [second,replacement] {
            do { _ = try await socket.receive(); #expect(try await socket.receive().isEmpty) }
            catch let error as POSIXError { #expect(error.code == .ECONNRESET) }
        }
        let listener = try #require(bound.withLock { $0 }); try await listener.closeFuture.get()
        let io = await transport.activity, activity = await core.activity
        #expect(!listener.isActive && io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0)
    }

    #if os(macOS) || os(iOS)
    @Test func bindFailurePreservesOtherListenerAndShutsOwnedEventLoop() async throws {
        let core = try await httpCore(), owner = HTTPEventLoopOwner(testingTransportServices:())
        try await withHTTP(core) { address,_ in
            let observed = Mutex(false)
            let duplicate = try HTTPTransport(server:core,configuration:.init(port:address.port,authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP)),makeEventLoops:{ owner },observeBoundChannel:{ _ in observed.withLock { $0 = true } })
            await #expect(throws:(any Error).self) { try await duplicate.run { _ in Issue.record("Occupied port became ready") } }
            #expect(!observed.withLock { $0 })
            let afterShutdown = owner.group.next().scheduleTask(in:.milliseconds(1)) { 42 }
            do { _ = try await afterShutdown.futureResult.get(); Issue.record("Owned event loop remained active after bind failure") }
            catch { if case EventLoopError.shutdown = error {} else { Issue.record("Unexpected event loop shutdown result: \(error)") } }
            let response = try await curlHTTP(address,data:rpcHTTP())
            #expect(response.exit == 0 && response.status == 200)
        }
    }
    #endif

    @Test func nativeHTTPShutdownWithNoConnections() async throws {
        try await withHTTP(httpCore()) { _,_ in }
    }

    @Test func nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose() async throws {
        try await withHTTP(httpCore()) { address,transport in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            try socket.request(rpcHTTP(method:"subscriptions/listen",params:#""notifications":{"toolsListChanged":true},"#),method:"subscriptions/listen")
            let ack = try await socket.receive(until:"notifications/subscriptions/acknowledged")
            #expect(String(decoding:ack,as:UTF8.self).contains("text/event-stream"))
            await transport.shutdown()
            let tail = try await socket.receive()
            let text = String(decoding:tail,as:UTF8.self)
            // The dated cancellation rules require notifications/cancelled for the listen
            // request on server teardown (every transport), then the graceful complete result.
            let cancelled = try #require(text.range(of:"notifications/cancelled"))
            let complete = try #require(text.range(of:"\"resultType\":\"complete\""))
            #expect(cancelled.lowerBound < complete.lowerBound)
        }
    }

    @Test func nativeHTTPRequestOwnerDrainElectsLastRemovalOrExpiry() async throws {
        let core = try await httpCore()
        let owners = HTTPRequestOwners()
        let identity = HTTPRequestOwners.Identity(principal:anonymousHTTP,origin:ScalarText("owner-election"))
        let first = try await owners.insert(identity)
        let last = try await owners.insert(identity)
        await owners.stop(server:core)
        async let drained = owners.waitForDrain(until:.now.advanced(by:.seconds(5)))
        await owners.remove(first)
        #expect(await owners.count == 1)
        await owners.remove(last)
        let completed = try await drained
        #expect(completed == .completed)
        let blocked = HTTPRequestOwners()
        let pending = try await blocked.insert(identity)
        await blocked.stop(server:core)
        let expired = try await blocked.waitForDrain(until:.now.advanced(by:.milliseconds(10)))
        #expect(expired == .expired)
        #expect(await blocked.count == 1)
        await blocked.remove(pending)
        #expect(await blocked.count == 0)
    }

    // Separate regression: retain the original D02 and revocation tests untouched.
    @Test func nativeHTTPOwnerDrainCooperativeWireTerminal() async throws {
        let trace = HTTPWriteTrace()
        let exercise: @Sendable (HTTPTransport.Address,HTTPTransport) async throws -> Void = { address,transport in
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            try socket.request(rpcHTTP(method:"subscriptions/listen",params:#""notifications":{"toolsListChanged":true},"#),method:"subscriptions/listen")
            let ack = try await socket.receive(until:"notifications/subscriptions/acknowledged")
            #expect(String(decoding:ack,as:UTF8.self).contains("text/event-stream"))
            await transport.shutdown()
            let tail = try await socket.receive()
            let text = String(decoding:tail,as:UTF8.self)
            let cancelled = try #require(text.range(of:"notifications/cancelled"))
            let complete = try #require(text.range(of:"\"resultType\":\"complete\""))
            #expect(cancelled.lowerBound < complete.lowerBound)
            let terminalChunk = tail.suffix(5) == Data("0\r\n\r\n".utf8)
            #expect(terminalChunk)
            print("HTTP_OWNER_COOPERATIVE_WIRE bytes=\(ack.count+tail.count) data=\((ack+tail).base64EncodedString())")
            try await waitHTTP({ let a = await transport.activity; return a.requests == 0 && a.connections == 0 })
            #expect(await transport.activity.writeTimeouts == 0)
        }
        #if DEBUG
        let phases = Mutex<[String]>([])
        try await withHTTP(httpCore(),drain:100,makeChannelTracker:{ limit in
            HTTPChannelTracker(limit:limit,phaseObserver:{ phase,_ in phases.withLock { $0.append(phase) } })
        },writeTrace:trace,body:exercise)
        let journal = phases.withLock { $0 }
        print("HTTP_OWNER_COOPERATIVE_PHASES \(journal.joined(separator:","))")
        let drained = try #require(journal.firstIndex(of:"requests.drain.completed"))
        let closing = try #require(journal.firstIndex(of:"channels.closeAll.enter"))
        #expect(drained < closing)
        #expect(!journal.contains("requests.drain.expired"))
        #else
        try await withHTTP(httpCore(),drain:100,writeTrace:trace,body:exercise)
        #endif
        let events = trace.snapshot.events
        let finishEvent = events.first { $0.phase == .callbackReturned && $0.invocation?.kind == .finish }
        let joinEvent = events.first { $0.phase == .childrenJoined }
        let removalEvent = events.first { $0.phase == .ownerRemoved }
        let closeEvent = events.first { $0.phase == .channelReleased }
        let finished = try #require(finishEvent)
        let joined = try #require(joinEvent)
        let removed = try #require(removalEvent)
        let closed = try #require(closeEvent)
        let ordered = finished.at <= joined.at && joined.at <= removed.at && finished.at <= closed.at
        #expect(ordered)
        let singleJoined = Self.ownerSingleChannelJoined(trace.snapshot)
        #expect(singleJoined)
        CPW03C2EvidenceChecks.dump(trace.snapshot,witness:nil)
    }

    // Unlike the C2 pressure/recovery classifier, this shutdown test deliberately
    // has exactly one connection. Do not weaken the existing two-channel gate.
    private static func ownerSingleChannelJoined(_ snapshot:HTTPWriteTrace.Snapshot) -> Bool {
        let events = snapshot.events
        guard !snapshot.invalid, !snapshot.overflow, snapshot.activeChannels == 0,
            events.last?.phase == .listenerJoined,
            events.filter({ $0.phase == .listenerJoined }).count == 1,
            !events.contains(where:{ $0.phase == .channelCloseFailed }) else { return false }
        func identity(_ phase:HTTPWriteTrace.Phase,_ field:(HTTPWriteTrace.Event)->UUID?) -> UUID? {
            let rows = events.filter { $0.phase == phase }
            return rows.count == 1 ? field(rows[0]) : nil
        }
        guard let channel = identity(.channelAccepted,{ $0.channel }),
            let connection = identity(.connectionEntered,{ $0.owner }),
            let exchange = identity(.exchangeEntered,{ $0.exchange }),
            let owner = identity(.ownerAttached,{ $0.owner }),
            channel == identity(.channelReleased,{ $0.channel }),
            connection == identity(.connectionReleased,{ $0.owner }),
            connection == identity(.stopWatcherReleased,{ $0.owner }),
            exchange == identity(.exchangeExited,{ $0.exchange }),
            owner == identity(.ownerRemoved,{ $0.owner }),
            events.filter({ $0.phase == .childrenJoined && $0.exchange == exchange }).count == 1,
            events.filter({ $0.phase == .senderTaken && $0.exchange == exchange }).count == 1 else { return false }
        let invocations = Dictionary(grouping:events.filter { $0.invocation != nil },by:{ $0.invocation!.id })
        return !invocations.isEmpty && invocations.values.allSatisfy { rows in
            let phases = rows.map(\.phase)
            return rows.allSatisfy { $0.channel == channel && $0.exchange == exchange } &&
                phases.filter { $0 == .armed }.count == 1 && phases.filter { $0 == .callbackEntered }.count == 1 &&
                phases.filter { [.completed,.aborted,.cancelled,.expired].contains($0) }.count == 1 &&
                phases.filter { [.callbackReturned,.callbackThrew].contains($0) }.count == 1
        }
    }

    #if DEBUG && os(Linux)
    @Test func nativeHTTPOwnerDrainBlockedWriterHardAbort() async throws {
        let probe = CPW03C1R4Probe(expectedKind:"body")
        defer { probe.release() }
        let phases = Mutex<[HTTPShutdownAbortEvidence.Phase]>([])
        let trace = HTTPWriteTrace()
        // Retain full trace even when a required assertion throws.
        defer { CPW03C2EvidenceChecks.dump(trace.snapshot,witness:nil) }
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,context in
            for _ in 1...32 {
                _ = try await context.log(.debug,data:.string(String(repeating:"x",count:16_000)))
                try await Task.sleep(for:.milliseconds(2))
            }
            try await Task.sleep(for:.seconds(60))
            throw CoreFailure.invalidState
        }
        let core = try await httpCore(tools:[tool],events:EventPolicy(queuedBytes:2_097_152,principalBytes:4_194_304,logIntervalMilliseconds:1,logRedactor:{$0}))
        try await withHTTP(core,mode:.sse,io:10_000,drain:100,connections:1,
            makeChannelTracker:{ limit in HTTPChannelTracker(limit:limit,afterInsert:{ channel in
                probe.accepted(channel)
                probe.rememberTraceChannel(channel,id:trace.identity(for:ObjectIdentifier(channel)))
            },phaseObserver:{ phase,count in phases.withLock { $0.append(.init(name:phase,count:count,at:.now)) } }) },
            observeBodyWrite:{ channel,event in probe.record(channel,event) },writeTrace:trace) { address,transport in
            let socket = try HTTPTestSocket(address,receiveWindow:1024); defer { socket.closeSocket() }
            socket.constrainReceiveWindow()
            let request = String(decoding:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),as:UTF8.self)
                .replacingOccurrences(of:"\"io.modelcontextprotocol/clientCapabilities\":{}",with:"\"io.modelcontextprotocol/logLevel\":\"debug\",\"io.modelcontextprotocol/clientCapabilities\":{}")
            try socket.request(Data(request.utf8),method:"tools/call")
            try await waitHTTP({ probe.sample(); return probe.ownerPendingBody() != nil },milliseconds:5_000)
            let blockedID = try #require(probe.ownerPendingBody())
            try #require(await transport.activity.requests == 1)
            let start = ContinuousClock.now
            await transport.shutdown()
            // No peer read or peer close before the hard abort and owner cleanup.
            try await waitHTTP({
                probe.sample()
                let a = await transport.activity
                let snap = trace.snapshot
                let joined = HTTPShutdownAbortEvidence.preDrainJoined(snap)
                return a.requests == 0 && a.connections == 0 && joined
            },milliseconds:5_000)
            let elapsed = start.duration(to:.now)
            let terminal = probe.target("body")
            #expect(terminal.correlated == 1)
            #expect(terminal.lastTerminalID == blockedID.uuidString)
            let retained = try #require(probe.retainedOwnerAbortWitness(id:blockedID))
            #expect(retained.id == blockedID)
            #expect(retained.qualified <= start)
            #expect(retained.breaks == 0)
            #expect(terminal.pending == 0)
            #expect(terminal.lastTerminalContinuity == retained.continuity)
            #expect(terminal.invalid.isEmpty)
            #expect(elapsed >= .milliseconds(100))
            #expect(await transport.activity.writeTimeouts == 0)
            let journal = phases.withLock { $0 }
            let snapshot = trace.snapshot
            let errors = HTTPShutdownAbortEvidence.errors(retained,blockedID:blockedID,stop:start,
                budget:.milliseconds(100),phases:journal,snapshot:snapshot)
            if let origin = snapshot.events.first?.at {
                HTTPShutdownAbortEvidence.dump(retained,stop:start,phases:journal,origin:origin)
            }
            print("HTTP_OWNER_ABORT_PHASES \(journal.map(\.name).joined(separator:","))")
            print("HTTP_OWNER_ABORT_CHECK errors=\(errors.joined(separator:","))")
            let qualifiedAbort = errors.isEmpty && terminal.pending == 0 && terminal.invalid.isEmpty &&
                terminal.correlated == 1 && terminal.lastTerminalID == blockedID.uuidString
            try #require(qualifiedAbort)
            let drainStart = ContinuousClock.now
            let drain = socket.r2ConfigureDrain(expand:true,closureVerified:qualifiedAbort)
            try #require(drain.valid)
            let captureStart = ContinuousClock.now
            let capture = await socket.c2r1Capture()
            if let origin = snapshot.events.first?.at {
                let drainUs = CPW03C2EvidenceChecks.microseconds(origin,drainStart)
                let captureUs = CPW03C2EvidenceChecks.microseconds(origin,captureStart)
                print("HTTP_OWNER_ABORT_CAPTURE errno=\(capture.errorNumber) elapsedUs=\(capture.elapsedUs) drainUs=\(drainUs) captureUs=\(captureUs)")
            }
            #expect(capture.admissibleTerminal)
            #expect(!capture.bytes.isEmpty)
            #expect(capture.bytes.suffix(5) != Data("0\r\n\r\n".utf8))
            #expect(!String(decoding:capture.bytes,as:UTF8.self).contains("\"resultType\":\"complete\""))
            print("HTTP_OWNER_HARD_ABORT id=\(blockedID.uuidString) terminal=\(capture.terminal.rawValue) bytes=\(capture.bytes.count) elapsed=\(elapsed) data=\(capture.bytes.base64EncodedString())")
        }
        let singleJoined = Self.ownerSingleChannelJoined(trace.snapshot)
        #expect(singleJoined)
        let events = trace.snapshot.events
        let noFinish = !events.contains { $0.invocation?.kind == .finish }
        let noWriteExpiry = !events.contains { $0.phase == .expired }
        #expect(noFinish)
        #expect(noWriteExpiry)
    }
    #endif

    @Test func nativeHTTPConfigurationRejectsAccidentalExposureAndDuplicateRun() async throws {
        #expect(throws:HTTPAdmission.Failure.invalidConfiguration) {
            _ = try HTTPTransport.Configuration(host:"0.0.0.0",authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP))
        }
        try await withHTTP(httpCore()) { _,transport in
            await #expect(throws:CoreFailure.duplicate) { try await transport.run { _ in Issue.record("Duplicate listener") } }
        }
    }

    @Test func nativeHTTPRepeatedShutdownClosesIdleKeepAliveConnections() async throws {
        for _ in 0..<3 {
            try await withHTTP(httpCore()) { address,transport in
                let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
                try socket.request(rpcHTTP())
                _ = try await socket.receive(until:"0\r\n\r\n")
                await transport.shutdown()
                #expect(try await socket.receive().isEmpty)
            }
        }
    }

    @Test func nativeTLSCatalogScopeChallengePrecedesProviderEffects() async throws {
        let effects = HTTPCallCounter()
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#),requiredScopes:[ScalarText("write")]) { _,_ in
            effects.increment(); return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool]),security:httpSecurity()) { address,_ in
            let result = try await curlHTTP(address,data:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),headers:["Mcp-Method: tools/call","Mcp-Name: wait","Authorization: Bearer good"])
            #expect(result.status == 403 && result.headers.contains("scope=\"write\"") && effects.count == 0)
        }
    }

    @Test func nativeTLSVerifiedPrincipalOverridesClientInfoAcrossRequests() async throws {
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,context in
            #expect(context.principal.issuer == ScalarText("https://issuer.example") && context.principal.resource == ScalarText("https://localhost/mcp"))
            return try parseHTTP("{\"resultType\":\"complete\",\"content\":[{\"type\":\"text\",\"text\":\"\(context.principal.subject.description)\"}]}")
        }
        try await withHTTP(httpCore(tools:[tool]),security:httpSecurity()) { address,_ in
            for (token,expected) in [("sentinel-secret","first"),("second","second")] {
                let forged = String(decoding:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),as:UTF8.self)
                    .replacingOccurrences(of:"\"io.modelcontextprotocol/clientCapabilities\":{}",with:"\"io.modelcontextprotocol/clientInfo\":{\"name\":\"forged\",\"version\":\"1\"},\"io.modelcontextprotocol/clientCapabilities\":{}")
                let result = try await curlHTTP(address,data:Data(forged.utf8),headers:["Mcp-Method: tools/call","Mcp-Name: wait","Authorization: Bearer \(token)"])
                #expect(result.status == 200)
                let text = try JSONParser().parseWithReport(Array(result.body)).result.objectValue?["result"]?.objectValue?["content"]?.arrayValue?.first?.objectValue?["text"]?.stringValue
                #expect(text == expected)
            }
        }
    }

    @Test func nativeHTTPDuplicateHostAndMirrorsHaveIndependentRejections() async throws {
        try await withHTTP(httpCore()) { address,_ in
            for (extra,status) in [("Host: evil.example\r\n",403),("Host: evil.example\r\nHost: third.example\r\n",403),("Mcp-Method: resources/list\r\n",400),("Origin: https://allowed.example\r\nOrigin: https://evil.example\r\n",403)] {
                let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
                let body = rpcHTTP()
                try socket.send(Data("POST /mcp HTTP/1.1\r\nHost: localhost\r\nAccept: application/json, text/event-stream\r\nContent-Type: application/json\r\nMCP-Protocol-Version: 2026-07-28\r\nMcp-Method: tools/list\r\n\(extra)Content-Length: \(body.count)\r\n\r\n".utf8)+body)
                let result = String(decoding:try await socket.receive(until:status == 400 ? "0\r\n\r\n" : nil),as:UTF8.self)
                #expect(result.contains("\(status)"))
                // Rejected before the body was read: the connection ends, and the response says so,
                // so keep-alive clients do not reuse it (the referee's dns-rebinding scenario).
                if status == 403 { #expect(result.lowercased().contains("\r\nconnection: close\r\n")) }
                if extra.hasPrefix("Mcp") {
                    let raw = Data(result.utf8)
                    let separator = try #require(raw.range(of:Data("\r\n\r\n".utf8)))
                    var chunks = raw[separator.upperBound...], body = Data()
                    while let end = chunks.range(of:Data("\r\n".utf8)) {
                        let count = try #require(Int(String(decoding:chunks[..<end.lowerBound],as:UTF8.self),radix:16))
                        chunks = chunks[end.upperBound...]; if count == 0 { break }
                        try #require(chunks.count >= count+2); body.append(chunks.prefix(count)); chunks = chunks.dropFirst(count+2)
                    }
                    let value = try JSONParser().parseWithReport(Array(body)).result
                    #expect(try value.objectValue?["error"]?.objectValue?["code"]?.numberValue?.integer(as:Int.self,limits:.balanced) == -32020)
                }
            }
        }
    }

    @Test func nativeHTTPVersionMismatchPrecedesUnsupportedVersionAndKeepsD01() async throws {
        try await withHTTP(httpCore()) { address,_ in
            let unsupported = Data(String(decoding:rpcHTTP(),as:UTF8.self).replacingOccurrences(of:"2026-07-28",with:"2025-11-25").utf8)
            let result = try await curlHTTP(address,data:unsupported)
            #expect(try result.status == 400 && codeHTTP(result) == -32020)
            let invalid = try await curlHTTP(address,data:Data(#"{"jsonrpc":"2.0","id":null,"method":"tools/list"}"#.utf8))
            #expect(try invalid.status == 400 && codeHTTP(invalid) == -32600)
            #expect(try JSONParser().parseWithReport(Array(invalid.body)).result.objectValue?["id"]?.isNull == true)
            for invalidID in ["null","true","1.5"] {
                let body = String(decoding:unsupported,as:UTF8.self).replacingOccurrences(of:"\"id\":1,",with:"\"id\":\(invalidID),")
                let genuine = try await curlHTTP(address,data:Data(body.utf8))
                #expect(try genuine.status == 400 && codeHTTP(genuine) == -32600)
                #expect(try JSONParser().parseWithReport(Array(genuine.body)).result.objectValue?["id"]?.isNull == true)
            }
        }
    }

    @Test func nativeHTTPSSEQuietStreamDisconnectCancelsSubscription() async throws {
        let core = try await httpCore()
        try await withHTTP(core,io:100) { address,_ in
            let socket = try HTTPTestSocket(address)
            try socket.request(rpcHTTP(method:"subscriptions/listen",params:#""notifications":{},"#),method:"subscriptions/listen")
            _ = try await socket.receive(until:"notifications/subscriptions/acknowledged")
            #expect(await core.activity.subscriptions == 1)
            socket.closeSocket()
            try await waitHTTP({ await core.activity.subscriptions == 0 },milliseconds:1000)
        }
    }

    #if DEBUG && os(Linux)
    // Historical physical characterization is opt-in; its REDs remain evidence.
    // The three prospectively qualified R2 modes below remain normal Debug tests.
    #if MCP_C2_HISTORICAL_CHARACTERIZATION
    @Test func nativeCPW03C1R4CharacterizeStaticResponse() async throws {
        try await characterizeCPW03C1R4(.staticResponse)
    }
    @Test func nativeCPW03C1R4CharacterizeHead() async throws {
        try await characterizeCPW03C1R4(.head)
    }
    @Test func nativeCPW03C1R4CharacterizeFinish() async throws {
        try await characterizeCPW03C1R4(.finish)
    }
    @Test func nativeCPW03C2QualifyStaticResponse() async throws { try await qualifyCPW03C2(.staticResponse) }
    @Test func nativeCPW03C2QualifyHead() async throws { try await qualifyCPW03C2(.head) }
    @Test func nativeCPW03C2QualifyFinish() async throws { try await qualifyCPW03C2(.finish) }
    @Test func nativeCPW03C2R1Static() async throws { try await qualifyCPW03C2R1(.staticResponse,prefill:0) }
    @Test func nativeCPW03C2R1Finish() async throws { try await qualifyCPW03C2R1(.finish,prefill:0) }
    @Test func nativeCPW03C2R1Head417() async throws { try await qualifyCPW03C2R1(.head,prefill:417) }
    @Test func nativeCPW03C2R1Head418() async throws { try await qualifyCPW03C2R1(.head,prefill:418) }
    @Test func nativeCPW03C2R1Head419() async throws { try await qualifyCPW03C2R1(.head,prefill:419) }
    @Test func nativeCPW03C2R1Head420() async throws { try await qualifyCPW03C2R1(.head,prefill:420) }
    @Test func nativeCPW03C2R1Head421() async throws { try await qualifyCPW03C2R1(.head,prefill:421) }
    @Test func nativeCPW03C2R2HeadDirectSmall() async throws { try await qualifyCPW03C2R2(.head,strategy:.direct,expand:false) }
    @Test func nativeCPW03C2R2HeadDirectDrain() async throws { try await qualifyCPW03C2R2(.head,strategy:.direct,expand:true) }
    @Test func nativeCPW03C2R2HeadBoundarySmall() async throws { try await qualifyCPW03C2R2(.head,strategy:.boundary,expand:false) }
    #endif
    @Test func nativeCPW03C2R2HeadBoundaryDrain() async throws { try await qualifyCPW03C2R2(.head,strategy:.boundary,expand:true) }
    @Test func nativeCPW03C2R2StaticDrain() async throws { try await qualifyCPW03C2R2(.staticResponse,expand:true) }
    @Test func nativeCPW03C2R2FinishDrain() async throws { try await qualifyCPW03C2R2(.finish,expand:true) }
    #endif

    @Test func nativeHTTPHeadAndStaticResponsesHaveSeparateJoinedWriteObservations() async throws {
        let core = try await httpCore()
        let events = Mutex<[HTTPBodyWriteObservation]>([])
        try await withHTTP(core, observeBodyWrite: { _, event in
            events.withLock { $0.append(event) }
        }) { address, transport in
            let staticReply = try await curlHTTP(address, method: "GET")
            #expect(staticReply.exit == 0 && staticReply.status == 405)
            let dynamicReply = try await curlHTTP(address, data: rpcHTTP())
            #expect(dynamicReply.exit == 0 && dynamicReply.status == 200)
            #expect(await transport.activity.writeTimeouts == 0)
        }
        let rows = events.withLock { $0 }
        // The original static/head/body boundaries plus exactly one joined
        // finish invocation. Completion is not a suspension witness.
        let enters = rows.filter { $0.phase == .entered }
        let returns = rows.filter { $0.phase == .returned }
        #expect(enters.map(\.kind) == [.staticResponse, .head, .body, .finish])
        #expect(returns.count == 4 && rows.count == 8)
        #expect(Set(enters.map(\.id)).count == 4)
        #expect(Set(returns.map(\.id)) == Set(enters.map(\.id)))
        for start in enters {
            let end = try #require(returns.first { $0.id == start.id })
            #expect(end.kind == start.kind && end.bytes == start.bytes && end.at >= start.at)
        }
    }

    @Test func nativeHTTPStalledWriterClosesAndReleasesTerminalOwnership() async throws {
        try await exerciseStalledHTTPWriter(.finite)
    }

    @Test func nativeHTTPStalledWriterCancelsLiveProviderAndRecovers() async throws {
        try await exerciseStalledHTTPWriter(.untilCancellation)
    }

    #if DEBUG
    #if os(Linux)
    // CPW02-R4: prospective kind-specific Linux contract. Run004's two
    // earlier names and RED/PASS results remain on their exact prior tree.
    @Test func nativeHTTPH4DataWritePressureWitness() async throws {
        try await exerciseH4Pressure(eventBytes: 16_000, requiredKind: .body)
    }

    @Test func nativeHTTPH4KeepaliveWritePressureWitness() async throws {
        try await exerciseH4Pressure(eventBytes: 80_000, requiredKind: .keepalive)
    }
    #else
    @Test func nativeHTTPH4CorrelatesNonWritableChannelAndPendingBodyWrite() async throws {
        try await exerciseH4Pressure(eventBytes: 80_000, requiredKind: nil)
    }
    #endif

    private func exerciseH4Pressure(eventBytes: Int, requiredKind: HTTPBodyWriteObservation.Kind?) async throws {
        let probe = H4WriteProbe()
        defer { probe.releaseChannels() }
        // Disconnected observer cannot manufacture either kind of evidence.
        let empty = H4WriteProbe(); empty.sample()
        let emptyOK = empty.witness == nil && !empty.cleanAndReadingControl &&
            empty.joinedWitness(for:.body) == nil && empty.joinedWitness(for:.keepalive) == nil
        #expect(emptyOK)
        let printWitness: @Sendable (String) -> Void = { phase in
            guard let requiredKind else { return }
            guard let witness = probe.joinedWitness(for:requiredKind) else {
                Issue.record("No joined, throwing H4 \(requiredKind) witness: \(probe.diagnostics) \(probe.auxiliaryDiagnostics)")
                return
            }
            let other: HTTPBodyWriteObservation.Kind = requiredKind == .body ? .keepalive : .body
            let wrongKindRejected = !witness.satisfies(other) && !witness.satisfies(.finish) &&
                !witness.satisfies(.head) && !witness.satisfies(.staticResponse)
            #expect(wrongKindRejected)
            #expect(witness.satisfies(requiredKind))
            print("H4_KIND_WITNESS phase=\(phase) kind=\(requiredKind) eventBytes=\(eventBytes) channel=1 epoch=\(witness.epoch) id=\(witness.id.uuidString) bytes=\(witness.bytes) duration=\(witness.elapsed) terminal=threw")
            if phase == "stall", emptyOK && wrongKindRejected {
                print("H4_KIND_NEGATIVE_CONTROL eventBytes=\(eventBytes) empty=true wrongKind=true")
            }
        }
        let observation = StalledWriterObservation(
            tracker:{ limit in HTTPChannelTracker(limit:limit,afterInsert:{ probe.accepted($0) }) },
            writer:{ channel,event in probe.write(channel,event) },
            sample:{ probe.sample() },
            afterStall:{
                print("H4_PRESSURE_DIAGNOSTICS phase=stall \(probe.diagnostics)")
                print("H4_AUX_DIAGNOSTICS phase=stall eventBytes=\(eventBytes) \(probe.auxiliaryDiagnostics)")
                if requiredKind != nil {
                    printWitness("stall")
                } else if let witness = probe.witness {
                    print("H4_BODY_WRITE_OVERLAP bytes=\(witness.bytes) duration=\(witness.elapsed)")
                    #expect(witness.elapsed >= .milliseconds(20))
                } else { Issue.record("No correlated non-writable interval on a pending body write: \(probe.diagnostics)") }
            },
            afterRecovery:{
                print("H4_PRESSURE_DIAGNOSTICS phase=recovery \(probe.diagnostics)")
                print("H4_AUX_DIAGNOSTICS phase=recovery eventBytes=\(eventBytes) \(probe.auxiliaryDiagnostics)")
                #expect(probe.cleanAndReadingControl, "\(probe.diagnostics)")
                if requiredKind != nil {
                    #expect(probe.exactReadingRecovery)
                    printWitness("recovery")
                }
            })
        try await exerciseStalledHTTPWriter(.untilCancellation,observation:observation,eventBytes:eventBytes)
    }
    #endif

    @Test func nativeHTTPConnectionCeilingRejectsOvershootAndRecovers() async throws {
        try await withHTTP(httpCore(),io:5000,connections:1) { address,transport in
            let first = try HTTPTestSocket(address); defer { first.closeSocket() }
            try await waitHTTP { await transport.activity.connections == 1 }
            let rejected = try HTTPTestSocket(address); defer { rejected.closeSocket() }
            #expect(try await rejected.receive().isEmpty)
            #expect(await transport.activity.connections == 1)
            first.closeSocket()
            try await waitHTTP { await transport.activity.connections == 0 }
            let admitted = try await curlHTTP(address,data:rpcHTTP())
            #expect(admitted.status == 200)
        }
    }

    @Test func nativeHTTPJSONSchema202012ValidatesInputAndOutputOnRealListener() async throws {
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object","properties":{"flag":{"const":true},"value":{"type":"string"}},"dependentRequired":{"flag":["value"]}},"outputSchema":{"type":"object","required":["answer"],"properties":{"answer":{"const":42}}}}"#)) { _,_ in
            try parseHTTP(#"{"resultType":"complete","content":[],"structuredContent":{"answer":42}}"#)
        }
        try await withHTTP(httpCore(tools:[tool])) { address,_ in
            let bad = try await curlHTTP(address,data:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{"flag":true},"#),headers:["Mcp-Method: tools/call","Mcp-Name: wait"])
            #expect(try bad.status == 400 && codeHTTP(bad) == -32602)
            let valid = try await curlHTTP(address,data:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{"flag":true,"value":"ok"},"#),headers:["Mcp-Method: tools/call","Mcp-Name: wait"])
            #expect(valid.status == 200)
            let value = try JSONParser().parseWithReport(Array(valid.body)).result
            #expect(try value.objectValue?["result"]?.objectValue?["structuredContent"]?.objectValue?["answer"]?.numberValue?.integer(as:Int.self,limits:.balanced) == 42)
        }
    }

    @Test func nativeHTTPParentTaskCancellationJoinsProviderAndSocket() async throws {
        let entered = HTTPCallCounter(),cancelled = HTTPCallCounter()
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.increment()
            do { try await Task.sleep(for:.seconds(60)) } catch { cancelled.increment(); throw error }
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        let core = try await httpCore(tools:[tool])
        let transport = try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP)))
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        try await withThrowingTaskGroup(of:Void.self) { group in
            group.addTask { do { try await transport.run { ready.continuation.yield($0) } } catch is CancellationError {} }
            var iterator = ready.stream.makeAsyncIterator(); let address = try #require(await iterator.next())
            let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
            socket.constrainReceiveWindow()
            try socket.request(rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),method:"tools/call")
            try await waitHTTP { entered.count == 1 }
            group.cancelAll(); try await group.waitForAll()
            #expect(cancelled.count == 1)
            _ = try await socket.receive()
        }
        let activity = await core.activity
        #expect(activity.active == 0 && activity.bufferedBytes == 0 && activity.requests == 0)
    }

    @Test func nativeHTTPBindFailurePreservesExistingListener() async throws {
        let core = try await httpCore()
        try await withHTTP(core) { address,_ in
            let duplicate = try HTTPTransport(server:core,configuration:.init(port:address.port,authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP)))
            await #expect(throws:(any Error).self) { try await duplicate.run { _ in Issue.record("Occupied port became ready") } }
            let valid = try await curlHTTP(address,data:rpcHTTP()); #expect(valid.status == 200)
        }
    }

    @Test func nativeHTTPShutdownClosesOnlyOwnedSubscriptionsOnSharedCore() async throws {
        let core = try await httpCore()
        func transport() throws -> HTTPTransport {
            try HTTPTransport(server:core,configuration:.init(authority:AuthorityPolicy(authorities:["localhost"],origins:[]),security:.loopbackDevelopment(anonymousHTTP),ioMilliseconds:1000,drainMilliseconds:100))
        }
        let a = try transport(),b = try transport()
        let readyA = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        let readyB = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        try await withThrowingTaskGroup(of:Void.self) { group in
            group.addTask { try await runHTTP(a,ready:readyA.continuation) }
            group.addTask { try await runHTTP(b,ready:readyB.continuation) }
            defer { group.cancelAll() }
            var ia = readyA.stream.makeAsyncIterator(),ib = readyB.stream.makeAsyncIterator()
            let sa = try HTTPTestSocket(#require(await ia.next())),sb = try HTTPTestSocket(#require(await ib.next()))
            defer { sa.closeSocket(); sb.closeSocket() }
            try sa.request(rpcHTTP(method:"subscriptions/listen",id:1,params:#""notifications":{"toolsListChanged":true},"#),method:"subscriptions/listen")
            try sb.request(rpcHTTP(method:"subscriptions/listen",id:2,params:#""notifications":{"toolsListChanged":true},"#),method:"subscriptions/listen")
            _ = try await sa.receive(until:"notifications/subscriptions/acknowledged")
            _ = try await sb.receive(until:"notifications/subscriptions/acknowledged")
            #expect(await core.activity.subscriptions == 2)
            await a.shutdown()
            try await waitHTTP { await core.activity.subscriptions == 1 }
            try await core.publish(.toolsChanged,audience:.requiringScopes([]))
            let continuing = try await sb.receive(until:"notifications/tools/list_changed")
            #expect(String(decoding:continuing,as:UTF8.self).contains("notifications/tools/list_changed"))
            let complete = try await sa.receive()
            #expect(String(decoding:complete,as:UTF8.self).contains("\"resultType\":\"complete\""))
            await b.shutdown(); try await group.waitForAll()
        }
        #expect(await core.activity.subscriptions == 0)
    }

    @Test func nativeHTTPHeaderDeadlineDoesNotExpireAnActiveResponse() async throws {
        let tool = ToolRegistration(definition:try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            try await Task.sleep(for:.milliseconds(300))
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        try await withHTTP(httpCore(tools:[tool]),io:100) { address,_ in
            let partial = try HTTPTestSocket(address); defer { partial.closeSocket() }
            try partial.send(Data("POST /mcp HTTP/1.1\r\nHost:".utf8))
            #expect(try await partial.receive().isEmpty)
            let active = try await curlHTTP(address,data:rpcHTTP(method:"tools/call",params:#""name":"wait","arguments":{},"#),headers:["Mcp-Method: tools/call","Mcp-Name: wait"])
            #expect(active.status == 200 && String(decoding:active.body,as:UTF8.self).contains("\"resultType\":\"complete\""))
        }
    }
    @Test func nativeTLSVerifierDeadlineCancelsAndRedactsOperationalFailure() async throws {
        let entered = HTTPCallCounter(),cancelled = HTTPCallCounter()
        let security = try await httpSecurity(verifier:HTTPAwaitingVerifier(entered:entered,cancelled:cancelled))
        try await withHTTP(httpCore(),security:security,io:100) { address,_ in
            let result = try await curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Bearer sentinel-secret"])
            #expect(result.status == 503 && result.body.isEmpty && entered.count == 1 && cancelled.count == 1)
            #expect(!result.headers.contains("sentinel-secret") && !result.headers.contains("invalid_token"))
        }
    }
    @Test func nativeTLSShutdownCancelsPendingVerifierAndJoinsConnection() async throws {
        let entered = HTTPCallCounter(),cancelled = HTTPCallCounter()
        let security = try await httpSecurity(verifier:HTTPAwaitingVerifier(entered:entered,cancelled:cancelled))
        try await withHTTP(httpCore(),security:security,io:5000) { address,transport in
            async let pending = curlHTTP(address,data:rpcHTTP(),headers:["Authorization: Bearer sentinel-secret"])
            try await waitHTTP { entered.count == 1 }
            let started = ContinuousClock.now
            await transport.shutdown()
            let result = try await pending
            #expect(cancelled.count == 1 && result.status != 200 && result.status != 401)
            #expect(ContinuousClock.now < started.advanced(by:.seconds(2)))
            #expect(!String(decoding:result.body,as:UTF8.self).contains("sentinel-secret"))
        }
    }


    @Test func nativeHTTPBufferedPipelineDoesNotSignalPeerClosure() async throws {
        for padding in [0, 1, 4096] {
            let entered = HTTPCallCounter(), cancelled = HTTPCallCounter()
            let release = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
            defer { release.continuation.finish() }
            let tool = ToolRegistration(definition: try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
                entered.increment()
                if entered.count == 1 {
                    var iterator = release.stream.makeAsyncIterator()
                    _ = await iterator.next()
                    if Task.isCancelled { cancelled.increment(); throw CancellationError() }
                }
                return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
            }
            try await withHTTP(httpCore(tools: [tool])) { address,transport in
                let socket = try HTTPTestSocket(address); defer { socket.closeSocket() }
                do {
                    try socket.request(rpcHTTP(method: "tools/call", params: #""name":"wait","arguments":{},"#), method: "tools/call")
                    try await waitHTTP { entered.count == 1 }
                    // Ordinary unread pipelined data must not look like EV_EOF.
                    let arguments = "\"name\":\"wait\",\"arguments\":{\"padding\":\"" + String(repeating: "x", count: padding) + "\"},"
                    try socket.request(rpcHTTP(method: "tools/call", id: 2, params: arguments), method: "tools/call", close: true)
                    try await Task.sleep(for: .milliseconds(50))
                    #expect(entered.count == 1 && cancelled.count == 0)
                    release.continuation.yield(())
                    let response = String(decoding: try await socket.receive(), as: UTF8.self)
                    #expect(response.contains("\"id\":1") && response.contains("\"id\":2"))
                    #expect(response.components(separatedBy: "\"resultType\":\"complete\"").count == 3)
                    #expect(entered.count == 2 && cancelled.count == 0)
                } catch { release.continuation.finish(); await transport.shutdown(); throw error }
            }
        }
    }

    @Test func nativeHTTPRepeatedFINReleasesOwnersAndRecovers() async throws {
        do {
        let entered = HTTPCallCounter(), cancelled = HTTPCallCounter()
        let tool = ToolRegistration(definition: try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.increment()
            do { try await Task.sleep(for: .seconds(60)) }
            catch { cancelled.increment(); throw error }
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        let core = try await httpCore(tools: [tool])
        try await withHTTP(core, connections: 1) { address,transport in
            do {
                for expected in 1...8 {
                    let socket = try HTTPTestSocket(address)
                    try socket.request(rpcHTTP(method: "tools/call", id: expected, params: #""name":"wait","arguments":{},"#), method: "tools/call")
                    try await waitHTTP { entered.count == expected }
                    socket.closeSocket() // Normal FIN; no linger/RST or speculative response head.
                    try await waitHTTP({ cancelled.count == expected }, milliseconds: 1000)
                    try await waitHTTP {
                        let state = await core.activity
                        return state.active == 0 && state.queued == 0 && state.requests == 0 && state.bufferedBytes == 0
                    }
                    let next = try await curlHTTP(address, data: rpcHTTP())
                    #expect(next.exit == 0 && next.status == 200)
                }
                #expect(entered.count == 8 && cancelled.count == 8)
            } catch { await transport.shutdown(); throw error }
        }
        }
    }

    @Test func nativeTLSPeerProcessExitCancelsBeforeResponseHead() async throws {
        do {
        let entered = HTTPCallCounter(), cancelled = HTTPCallCounter()
        let tool = ToolRegistration(definition: try parseHTTP(#"{"name":"wait","inputSchema":{"type":"object"}}"#)) { _,_ in
            entered.increment()
            do { try await Task.sleep(for: .seconds(60)) }
            catch { cancelled.increment(); throw error }
            return try parseHTTP(#"{"resultType":"complete","content":[]}"#)
        }
        let security = try await httpSecurity()
        try await withHTTP(httpCore(tools: [tool]), security: security, mode: .sse) { address,transport in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("mcp-tls-peer-" + UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            let input = directory.appendingPathComponent("input")
            let output = directory.appendingPathComponent("output")
            try rpcHTTP(method: "tools/call", params: #""name":"wait","arguments":{},"#).write(to: input)
            let client = Process()
            client.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            client.arguments = ["-sS", "--http1.1", "--max-time", "5", "--noproxy", "*",
                "--cacert", try httpResource("test-cert").path, "-o", output.path,
                "-H", "Host: localhost", "-H", "Content-Type: application/json", "-H", "Accept: application/json, text/event-stream",
                "-H", "MCP-Protocol-Version: 2026-07-28", "-H", "Mcp-Method: tools/call", "-H", "Mcp-Name: wait",
                "-H", "Authorization: Bearer good", "--data-binary", "@" + input.path,
                "https://127.0.0.1:\(address.port)/mcp"]
            client.standardOutput = FileHandle.nullDevice; client.standardError = FileHandle.nullDevice
            async let completion = ownedHTTPClientExit(client)
            do {
                try await waitHTTP { entered.count == 1 }
                #expect((try? Data(contentsOf: output))?.isEmpty ?? true)
                client.terminate() // Only this owned subprocess; TLS is already authenticated.
                let status = try await completion
                #expect(status != 0)
                try await waitHTTP({ cancelled.count == 1 }, milliseconds: 1000)
            } catch {
                if client.isRunning { client.terminate() }
                await transport.shutdown()
                _ = try? await completion
                throw error
            }
        }
        }
    }

}

private struct HTTPAwaitingVerifier:TokenVerifier {
    let entered:HTTPCallCounter,cancelled:HTTPCallCounter
    func verify(_ bearerToken:String,forResource resource:ScalarText) async throws -> VerifiedAccessToken {
        entered.increment()
        do { try await Task.sleep(for:.seconds(60)) } catch { cancelled.increment(); throw error }
        throw HTTPAdmission.Failure.malformed
    }
}

@concurrent private func ownedHTTPClientExit(_ process: Process) async throws -> Int32 {
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int32, any Error>) in
        process.terminationHandler = { process in continuation.resume(returning: process.terminationStatus) }
        do { try process.run() } catch { continuation.resume(throwing: error) }
    }
}
