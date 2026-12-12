// SPDX-License-Identifier: Apache-2.0
import AsyncHTTPClient
import Foundation
import Synchronization
import Testing
import JSON
import MCPClient
import MCPHTTP
import MCPHTTPClient
import MCPProtocol
import MCPServer
import NIOCore
import NIOHTTP1
import NIOPosix

private final class LocalAccess: HTTPAccessPolicy {
    private struct State {
        var revoked: Set<String> = []
        var verifierCalls = 0
        var methodCalls = 0
        var scopeCalls = 0
    }
    private let state = Mutex(State())
    static let reader = VerifiedPrincipal(subject: ScalarText("reader"),
        issuer: ScalarText("local-app"), resource: ScalarText("library"), scopes: [ScalarText("read")])
    static let writer = VerifiedPrincipal(subject: ScalarText("writer"),
        issuer: ScalarText("local-app"), resource: ScalarText("library"), scopes: [ScalarText("read"), ScalarText("write")])

    var calls: Int { state.withLock { $0.verifierCalls } }
    var methodCalls: Int { state.withLock { $0.methodCalls } }
    var scopeCalls: Int { state.withLock { $0.scopeCalls } }
    func revoke(_ token: String) { state.withLock { _ = $0.revoked.insert(token) } }

    func authenticate(headers: HeaderFields) async throws -> VerifiedPrincipal {
        let token = try HTTPBearerCredentials.token(in: headers)
        let principal: VerifiedPrincipal? = state.withLock {
            $0.verifierCalls += 1
            guard !$0.revoked.contains(token) else { return nil }
            switch token {
            case "reader-fixture": return Self.reader
            case "writer-fixture": return Self.writer
            default: return nil
            }
        }
        guard let principal else {
            throw HTTPAccessFailure(response: try .init(status: 401,
                fields: [.init("WWW-Authenticate", #"Bearer error="invalid_token""#)]))
        }
        return principal
    }
    func authorize(_ principal: VerifiedPrincipal, method: WireMethod, name: ScalarText?) throws {
        state.withLock { $0.methodCalls += 1 }
        if name == ScalarText("methodDenied") { throw HTTPAccessFailure(response: try .init(status: 403)) }
    }
    func authorize(_ principal: VerifiedPrincipal, requiredScopes: Set<ScalarText>) throws {
        state.withLock { $0.scopeCalls += 1 }
        guard requiredScopes.isSubset(of: principal.scopes) else {
            throw HTTPAccessFailure(response: try .init(status: 403))
        }
    }
    // Supplemental methods default to denial. No OAuth metadata or OAuth module.
    func metadata(path: String) -> HTTPStaticResponse? { nil }
}

private struct PinnedLocalAuthorizer: HTTPClientAuthorizing {
    let endpoint: URL
    let token: String
    struct WrongEndpoint: Error {}
    func authorizationHeaders(for endpoint: URL) throws -> [(name: String, value: String)] {
        guard endpoint == self.endpoint, endpoint.scheme == "http",
              let host = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)?.host,
              ["127.0.0.1", "[::1]", "::1"].contains(host),
              endpoint.user == nil, endpoint.password == nil, endpoint.port != nil else { throw WrongEndpoint() }
        return [("Authorization", "Bearer " + token)]
    }
    func handleChallenge(_ challenge: HTTPAuthorizationChallenge) -> Bool { false }
}

private func localJSON(_ text: String) throws -> JSON {
    try WireCodec.parse(Array(text.utf8), limits: .balanced).result
}

private final class LocalWrites: Sendable {
    private let value = Mutex(0)
    func increment() { value.withLock { $0 += 1 } }
    var count: Int { value.withLock { $0 } }
}

private func localServer(_ writes: LocalWrites) async throws -> Server {
    let readable = ToolRegistration(definition: try localJSON(#"{"name":"read","inputSchema":{"type":"object"}}"#),
        requiredScopes: [ScalarText("read")]) { _, context in
            #expect(context.principal.issuer == ScalarText("local-app"))
            #expect(context.principal.resource == ScalarText("library"))
            #expect(context.principal.scopes.contains(ScalarText("read")))
            return try localJSON(#"{"resultType":"complete","content":[{"type":"text","text":"\#(context.principal.subject.description)"}]}"#)
        }
    let writable = ToolRegistration(definition: try localJSON(#"{"name":"write","inputSchema":{"type":"object"}}"#),
        requiredScopes: [ScalarText("write")]) { _, context in
            #expect(context.principal.subject == ScalarText("writer"))
            writes.increment()
            return try localJSON(#"{"resultType":"complete","content":[]}"#)
        }
    let denied = ToolRegistration(definition: try localJSON(#"{"name":"methodDenied","inputSchema":{"type":"object"}}"#)) { _, _ in
        Issue.record("Denied method reached provider")
        return try localJSON(#"{"resultType":"complete","content":[]}"#)
    }
    return try await Server.make(info: localJSON(#"{"name":"loopback-protected-tests","version":"1"}"#),
        catalog: ServerCatalog(tools: [readable, writable, denied], listChanged: [.listTools]),
        cursors: CursorProtector(keys: [.init(identifier: ScalarText("c"), material: Data(repeating: 4, count: 32))],
            active: ScalarText("c"), clock: { 1000 }))
}

private func withLocalClient(_ body: (HTTPClient) async throws -> Void) async throws {
    // The local credential must never be forwarded to a redirected endpoint or proxy.
    let client = HTTPClient(configuration: .init(redirectConfiguration: .disallow, proxy: nil))
    do { try await body(client) }
    catch {
        let operationError = error
        do { try await client.shutdown() }
        catch { Issue.record("Local HTTP client cleanup failed") }
        throw operationError
    }
    try await client.shutdown()
}

private func withLocalListener(_ server: Server, access: LocalAccess, host: String = "127.0.0.1", port: Int = 0,
    body: (URL, HTTPTransport) async throws -> Void) async throws {
    let authority = host == "::1" ? "[::1]" : host
    let transport = try HTTPTransport(server: server, configuration: .init(host: host, port: port,
        authority: AuthorityPolicy(authorities: [authority], origins: [], portPolicy: .boundListener),
        security: .loopbackProtected(access), ioMilliseconds: 10_000, drainMilliseconds: 100))
    let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy: .bufferingNewest(1))
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask {
            defer { ready.continuation.finish() }
            try await transport.run { ready.continuation.yield($0) }
        }
        var iterator = ready.stream.makeAsyncIterator()
        guard let address = await iterator.next() else {
            try await group.waitForAll()
            throw CoreFailure.disconnected
        }
        #expect(!address.tls)
        #expect(address.host == host)
        do {
            try await body(try #require(URL(string: "http://\(authority):\(address.port)/mcp")), transport)
        } catch {
            await transport.shutdown()
            group.cancelAll()
            throw error
        }
        await transport.shutdown()
        try await group.waitForAll()
        let activity = await transport.activity
        #expect(activity.connections == 0 && activity.requests == 0)
    }
}

private struct LocalReply: Sendable {
    let status: Int
    let challenges: [String]
    let body: Data
}
private func localRequest(_ client: HTTPClient, _ endpoint: URL, method: String = "tools/list",
    name: String? = nil, headers: [(String, String)] = []) async throws -> LocalReply {
    var request = HTTPClientRequest(url: endpoint.absoluteString)
    request.method = .POST
    request.headers.add(name: "Content-Type", value: "application/json")
    request.headers.add(name: "Accept", value: "application/json, text/event-stream")
    request.headers.add(name: "MCP-Protocol-Version", value: "2026-07-28")
    request.headers.add(name: "Mcp-Method", value: method)
    if let name { request.headers.add(name: "Mcp-Name", value: name) }
    for (key, value) in headers { request.headers.add(name: key, value: value) }
    let parameters = name.map { #""name":"\#($0)","arguments":{},"# } ?? ""
    let json = #"{"jsonrpc":"2.0","id":1,"method":"\#(method)","params":{\#(parameters)"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{}}}}"#
    request.body = .bytes(ByteBuffer(string: json))
    let response = try await client.execute(request, timeout: .seconds(10))
    let bytes = try await response.body.collect(upTo: 65_536)
    return .init(status: Int(response.status.code), challenges: response.headers["WWW-Authenticate"],
        body: Data(bytes.readableBytesView))
}

private func waitForLocalWitness(_ condition: @escaping @Sendable () async -> Bool) async throws {
    let end = ContinuousClock.now.advanced(by: .seconds(5))
    while !(await condition()) {
        guard ContinuousClock.now < end else { throw CoreFailure.deadline }
        try await Task.sleep(for: .milliseconds(5))
    }
}

@Suite(.serialized) struct LoopbackProtectedCases {
    @Test(arguments: ["0.0.0.0", "::", "127.0.0.2", "localhost", "192.0.2.1", "::ffff:127.0.0.1"])
    func rejectsNonLiteralLoopbackBind(_ host: String) throws {
        #expect(throws: HTTPAdmission.Failure.invalidConfiguration) {
            _ = try HTTPTransport.Configuration(host: host,
                authority: AuthorityPolicy(authorities: ["127.0.0.1"], origins: []), security: .loopbackProtected(LocalAccess()))
        }
    }

    @Test func bearerParserPreservesExistingSyntaxAndBound() throws {
        for value in ["Bearer", "Bearer ", "Bearer a b", "Bearer ===", "Bearer a=b", "Bearer x\t", " Bearer x", "Bearer é"] {
            #expect(throws: HTTPBearerCredentials.Failure.invalidRequest) {
                _ = try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", value)], allowObsoleteText: true))
            }
        }
        #expect(throws: HTTPBearerCredentials.Failure.missingToken) {
            _ = try HTTPBearerCredentials.token(in: HeaderFields([]))
        }
        #expect(throws: HTTPBearerCredentials.Failure.missingToken) {
            _ = try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", "Basic abc")]))
        }
        #expect(throws: HTTPBearerCredentials.Failure.invalidRequest) {
            _ = try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", "Bearer a"), .init("authorization", "Bearer a")]))
        }
        #expect(try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", "bEaReR  abc-._~+/=")])) == "abc-._~+/=")
        let maximum = String(repeating: "x", count: 8185)
        #expect(try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", "Bearer " + maximum)])) == maximum)
        #expect(throws: HTTPBearerCredentials.Failure.invalidRequest) {
            _ = try HTTPBearerCredentials.token(in: HeaderFields([.init("Authorization", "Bearer " + maximum + "x")]))
        }
    }

    @Test func localBearerAuthenticationScopesRevocationAndPublicClient() async throws {
        let access = LocalAccess(), writes = LocalWrites()
        let server = try await localServer(writes)
        try await withLocalClient { http in
            try await withLocalListener(server, access: access) { endpoint, _ in
                let absent = try await localRequest(http, endpoint)
                #expect(absent.status == 401 && absent.challenges == ["Bearer"])
                let malformed = try await localRequest(http, endpoint, headers: [("Authorization", "Bearer a b")])
                #expect(malformed.status == 400 && malformed.challenges == [#"Bearer error="invalid_request""#])
                let duplicated = try await localRequest(http, endpoint,
                    headers: [("Authorization", "Bearer reader-fixture"), ("Authorization", "Bearer writer-fixture")])
                #expect(duplicated.status == 400)
                let unsupported = try await localRequest(http, endpoint, headers: [("Authorization", "Basic abc")])
                #expect(unsupported.status == 401 && unsupported.challenges == ["Bearer"])
                for extra in [("Host", "foreign.example"), ("Origin", "https://foreign.example")] {
                    let refused = try await localRequest(http, endpoint,
                        headers: [("Authorization", "Bearer reader-fixture"), extra])
                    #expect(refused.status == 403)
                }
                #expect(access.calls == 0)
                let invalid = try await localRequest(http, endpoint, headers: [("Authorization", "Bearer rejected-fixture")])
                #expect(invalid.status == 401 && invalid.challenges == [#"Bearer error="invalid_token""#])
                #expect(access.calls == 1 && invalid.body.isEmpty)

                let authorizer = PinnedLocalAuthorizer(endpoint: endpoint, token: "reader-fixture")
                #expect(throws: PinnedLocalAuthorizer.WrongEndpoint.self) {
                    _ = try authorizer.authorizationHeaders(for: #require(URL(string: "http://192.0.2.1/mcp")))
                }
                let reader = Client(transport: HTTPClientTransport(endpoint: endpoint, client: http,
                    timeout: .seconds(10), authorization: authorizer))
                let discovery = try await reader.discover()
                #expect(discovery.supportedVersions.contains("2026-07-28"))
                let tools = try await reader.listTools()
                #expect(tools.items.map(\.name).sorted() == ["methodDenied", "read"])
                let result = try await reader.callTool("read")
                #expect(result.text == "reader")
                let denied = try await localRequest(http, endpoint, method: "tools/call", name: "write",
                    headers: [("Authorization", "Bearer reader-fixture")])
                #expect(denied.status == 403 && writes.count == 0)
                let deniedMethod = try await localRequest(http, endpoint, method: "tools/call", name: "methodDenied",
                    headers: [("Authorization", "Bearer writer-fixture")])
                #expect(deniedMethod.status == 403)
                let permitted = try await localRequest(http, endpoint, method: "tools/call", name: "write",
                    headers: [("Authorization", "Bearer writer-fixture")])
                #expect(permitted.status == 200 && writes.count == 1)
                #expect(access.methodCalls > 0 && access.scopeCalls > 0)
                access.revoke("reader-fixture")
                let revoked = try await localRequest(http, endpoint, headers: [("Authorization", "Bearer reader-fixture")])
                #expect(revoked.status == 401 && revoked.challenges == [#"Bearer error="invalid_token""#])
                let surviving = try await localRequest(http, endpoint, headers: [("Authorization", "Bearer writer-fixture")])
                #expect(surviving.status == 200)
            }
        }
        let activity = await server.activity
        #expect(activity.active == 0 && activity.requests == 0 && activity.subscriptions == 0)
    }

    @Test func revocationEndsOnlyTheOwnedSubscription() async throws {
        struct Observation {
            var readerAck = false, writerAck = false
            var readerEnded = false, writerEnded = false
            var readerEvents = 0, writerEvents = 0
            var readerTermination = ""
        }
        let observed = Mutex(Observation())
        let access = LocalAccess(), server = try await localServer(LocalWrites())
        try await withLocalClient { http in
            try await withLocalListener(server, access: access) { endpoint, transport in
                let reader = Client(transport: HTTPClientTransport(endpoint: endpoint, client: http,
                    timeout: .seconds(15), authorization: PinnedLocalAuthorizer(endpoint: endpoint, token: "reader-fixture")))
                let writer = Client(transport: HTTPClientTransport(endpoint: endpoint, client: http,
                    timeout: .seconds(15), authorization: PinnedLocalAuthorizer(endpoint: endpoint, token: "writer-fixture")))
                try await withThrowingTaskGroup(of: Void.self) { group in
                    group.addTask {
                        let outcome: String
                        do {
                            try await reader.listen(SubscriptionFilter(toolsListChanged: true)) { event in
                                switch event {
                                case .acknowledged: observed.withLock { $0.readerAck = true }
                                case .toolsChanged: observed.withLock { $0.readerEvents += 1 }
                                default: break
                                }
                            }
                            outcome = "complete"
                        } catch let error as ClientError where error == .noResponse {
                            outcome = "noResponse"
                        } catch let error as HTTPClientError where error == .remoteConnectionClosed || error == .cancelled {
                            outcome = "transportClosed"
                        } catch is CancellationError {
                            outcome = "cancelled"
                        } catch {
                            Issue.record("Unexpected revoked stream outcome: \(type(of: error))")
                            throw error
                        }
                        observed.withLock { $0.readerEnded = true; $0.readerTermination = outcome }
                    }
                    group.addTask {
                        try await writer.listen(SubscriptionFilter(toolsListChanged: true)) { event in
                            switch event {
                            case .acknowledged: observed.withLock { $0.writerAck = true }
                            case .toolsChanged: observed.withLock { $0.writerEvents += 1 }
                            default: break
                            }
                        }
                        observed.withLock { $0.writerEnded = true }
                    }
                    do {
                        try await waitForLocalWitness {
                            let state = observed.withLock { $0 }
                            let subscriptions = await server.activity.subscriptions
                            return state.readerAck && state.writerAck && subscriptions == 2
                        }
                        let before = observed.withLock { $0 }
                        try #require(!before.readerEnded && !before.writerEnded)
                        access.revoke("reader-fixture")
                        await server.revokeSubscriptions(for: LocalAccess.reader)
                        try await waitForLocalWitness {
                            let state = observed.withLock { $0 }
                            let subscriptions = await server.activity.subscriptions
                            return state.readerEnded && subscriptions == 1
                        }
                        let after = observed.withLock { $0 }
                        #expect(!after.writerEnded)
                        #expect(["complete", "noResponse", "transportClosed", "cancelled"].contains(after.readerTermination))
                        print("LOOPBACK_REVOCATION reader=\(after.readerTermination) siblingActive=true")
                        let revoked = try await localRequest(http, endpoint, headers: [("Authorization", "Bearer reader-fixture")])
                        #expect(revoked.status == 401)
                        try await server.publish(.toolsChanged, audience: .principal(LocalAccess.writer))
                        try await waitForLocalWitness { observed.withLock { $0.writerEvents == 1 } }
                        #expect(observed.withLock { $0.readerEvents == 0 })
                        await transport.shutdown()
                        try await group.waitForAll()
                        #expect(observed.withLock { $0.writerEnded })
                    } catch {
                        await transport.shutdown()
                        group.cancelAll()
                        throw error
                    }
                }
            }
        }
        let activity = await server.activity
        #expect(activity.active == 0 && activity.requests == 0 && activity.subscriptions == 0)
    }

    @Test func dualLoopbackListenersSharePortAndJoinIndependently() async throws {
        let access = LocalAccess(), server = try await localServer(LocalWrites())
        try await withLocalClient { http in
            try await withLocalListener(server, access: access) { ipv4, _ in
                let port = try #require(ipv4.port)
                try await withLocalListener(server, access: access, host: "::1", port: port) { ipv6, _ in
                    #expect(ipv6.port == port)
                    for endpoint in [ipv4, ipv6] {
                        let client = Client(transport: HTTPClientTransport(endpoint: endpoint, client: http,
                            timeout: .seconds(10), authorization: PinnedLocalAuthorizer(endpoint: endpoint, token: "reader-fixture")))
                        let result = try await client.callTool("read")
                        #expect(result.text == "reader")
                    }
                }
                // Shutting down the IPv6 listener must not shut down the IPv4 one.
                let surviving = try await localRequest(http, ipv4, headers: [("Authorization", "Bearer reader-fixture")])
                #expect(surviving.status == 200)
            }
        }
        let activity = await server.activity
        #expect(activity.active == 0 && activity.requests == 0 && activity.subscriptions == 0)
    }
}


// Consumer-closure witnesses, intentionally separate from LoopbackProtectedCases.
// No production source, original test assertions, or dependency changes.
private let closureNamespace = ScalarText("com.example/local-closure")
private let closureMethod = ScalarText("com.example/local-closure/run")
private let closureResult = ScalarText("com.example/local-closure/done")

private final class ClosureSupplementalAccess: HTTPAccessPolicy {
    private let base = LocalAccess()
    private let allowed: Bool
    private let observed = Mutex<[String]>([])
    init(allowed: Bool) { self.allowed = allowed }
    var methods: [String] { observed.withLock { $0 } }
    var coreCalls: Int { base.methodCalls }
    var scopeCalls: Int { base.scopeCalls }
    func authenticate(headers: HeaderFields) async throws -> VerifiedPrincipal {
        try await base.authenticate(headers: headers)
    }
    func authorize(_ principal: VerifiedPrincipal, method: WireMethod, name: ScalarText?) throws {
        try base.authorize(principal, method: method, name: name)
    }
    func authorizeSupplemental(_ principal: VerifiedPrincipal, method: ScalarText) throws {
        observed.withLock { $0.append(principal.subject.description + ":" + method.description) }
        guard allowed && method == closureMethod else {
            throw HTTPAccessFailure(response: try .init(status: 403))
        }
    }
    func authorize(_ principal: VerifiedPrincipal, requiredScopes: Set<ScalarText>) throws {
        try base.authorize(principal, requiredScopes: requiredScopes)
    }
    func metadata(path: String) -> HTTPStaticResponse? { nil }
}

private func closureServer(_ effects: LocalWrites) async throws -> Server {
    let registration = ExtensionRegistration(identifier: closureNamespace,
        settingsSchema: try localJSON(#"{"type":"object","properties":{"version":{"const":1}},"required":["version"]}"#),
        requests: [.init(method: closureMethod,
            parametersSchema: try localJSON(#"{"type":"object","properties":{"count":{"type":"integer"}},"required":["count"],"additionalProperties":false}"#),
            resultTypes: [closureResult], requiredScopes: [ScalarText("write")]) { _, context in
                #expect(context.method.core == nil && context.method.extensionNamespace == closureNamespace)
                #expect(context.principal == LocalAccess.writer)
                effects.increment()
                return try localJSON(#"{"resultType":"com.example/local-closure/done","value":2}"#)
            }],
        results: [.init(type: closureResult,
            schema: try localJSON(#"{"type":"object","properties":{"value":{"type":"integer"}},"required":["value"]}"#))])
    return try await Server.make(info: localJSON(#"{"name":"consumer-closure","version":"1"}"#),
        catalog: ServerCatalog(extensions: [registration]),
        cursors: CursorProtector(keys: [.init(identifier: ScalarText("closure"), material: Data(repeating: 7, count: 32))],
            active: ScalarText("closure"), clock: { 1000 }))
}

private func withClosureListener(_ server: Server, security: HTTPTransport.Security,
    body: (URL, HTTPTransport) async throws -> Void) async throws {
    let listener = try HTTPTransport(server: server, configuration: .init(host: "127.0.0.1", port: 0,
        authority: AuthorityPolicy(authorities: ["127.0.0.1"], origins: [], portPolicy: .boundListener),
        security: security, ioMilliseconds: 10_000, drainMilliseconds: 100))
    let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy: .bufferingNewest(1))
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask {
            defer { ready.continuation.finish() }
            try await listener.run { ready.continuation.yield($0) }
        }
        var iterator = ready.stream.makeAsyncIterator()
        guard let address = await iterator.next() else {
            try await group.waitForAll()
            throw CoreFailure.disconnected
        }
        #expect(!address.tls && address.host == "127.0.0.1")
        do {
            try await body(try #require(URL(string: "http://127.0.0.1:\(address.port)/mcp")), listener)
        } catch {
            await listener.shutdown()
            group.cancelAll()
            throw error
        }
        await listener.shutdown()
        try await group.waitForAll()
        let activity = await listener.activity
        #expect(activity.connections == 0 && activity.requests == 0)
    }
}

private func supplementalRequest(_ http: HTTPClient, _ endpoint: URL, token: String) async throws -> LocalReply {
    var request = HTTPClientRequest(url: endpoint.absoluteString)
    request.method = .POST
    request.headers.add(name: "Content-Type", value: "application/json")
    request.headers.add(name: "Accept", value: "application/json, text/event-stream")
    request.headers.add(name: "MCP-Protocol-Version", value: "2026-07-28")
    request.headers.add(name: "Mcp-Method", value: closureMethod.description)
    request.headers.add(name: "Authorization", value: "Bearer " + token)
    request.body = .bytes(ByteBuffer(string: #"{"jsonrpc":"2.0","id":1,"method":"com.example/local-closure/run","params":{"count":1,"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientCapabilities":{"extensions":{"com.example/local-closure":{"version":1}}}}}}"#))
    let response = try await http.execute(request, timeout: .seconds(10))
    let bytes = try await response.body.collect(upTo: 65_536)
    return .init(status: Int(response.status.code), challenges: response.headers["WWW-Authenticate"], body: Data(bytes.readableBytesView))
}

// A synthetic local redirect source and destination, independent of the SDK
// server. The destination observes every HTTP request, including requests
// that arrive without credentials. Never open a non-loopback connection.
private final class ClosureRedirectObservation: Sendable {
    private let entries = Mutex<[String?]>([])
    func append(_ authorization: String?) { entries.withLock { $0.append(authorization) } }
    var all: [String?] { entries.withLock { $0 } }
}

private func closureRedirectRespond(
    _ connection: NIOAsyncChannel<HTTPServerRequestPart, HTTPServerResponsePart>,
    observation: ClosureRedirectObservation, destination: URL?
) async throws {
    try await connection.executeThenClose { inbound, outbound in
        var authorization: String?
        for try await part in inbound {
            if case .head(let head) = part { authorization = head.headers.first(name: "Authorization") }
            guard case .end = part else { continue }
            observation.append(authorization)
            var headers = HTTPHeaders([("Connection", "close"), ("Content-Length", "0")])
            if let destination { headers.add(name: "Location", value: destination.absoluteString) }
            let status: HTTPResponseStatus = destination == nil ? .ok : .temporaryRedirect
            try await outbound.write(.head(HTTPResponseHead(version: .http1_1, status: status, headers: headers)))
            try await outbound.write(.end(nil))
            return
        }
    }
}

private func withClosureRedirectServer(destination: URL? = nil,
    body: (URL, ClosureRedirectObservation) async throws -> Void) async throws {
    let listener = try await ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
        .bind(host: "127.0.0.1", port: 0) { channel in
            channel.eventLoop.makeCompletedFuture {
                try channel.pipeline.syncOperations.configureHTTPServerPipeline()
                return try NIOAsyncChannel<HTTPServerRequestPart, HTTPServerResponsePart>(wrappingChannelSynchronously: channel)
            }
        }
    let port = try #require(listener.channel.localAddress?.port)
    let observation = ClosureRedirectObservation()
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask {
            try await listener.executeThenClose { connections in
                for try await connection in connections {
                    try await closureRedirectRespond(connection, observation: observation, destination: destination)
                }
            }
        }
        defer { group.cancelAll() }
        try await body(try #require(URL(string: "http://127.0.0.1:\(port)/mcp")), observation)
    }
}

@Suite(.serialized) struct LoopbackConsumerClosureCases {
    @Test func supplementalAuthorizationRequiresExplicitPermissionAndCatalogScope() async throws {
        let effects = LocalWrites(), server = try await closureServer(effects)
        try await withLocalClient { http in
            // The default protocol implementation must deny even a principal
            // with sufficient catalog scopes.
            try await withClosureListener(server, security: .loopbackProtected(LocalAccess())) { endpoint, _ in
                let denied = try await supplementalRequest(http, endpoint, token: "writer-fixture")
                #expect(denied.status == 403 && effects.count == 0)
            }
            let explicitDeny = ClosureSupplementalAccess(allowed: false)
            try await withClosureListener(server, security: .loopbackProtected(explicitDeny)) { endpoint, _ in
                let denied = try await supplementalRequest(http, endpoint, token: "writer-fixture")
                #expect(denied.status == 403 && effects.count == 0)
                #expect(explicitDeny.methods == ["writer:com.example/local-closure/run"])
                #expect(explicitDeny.scopeCalls == 0 && explicitDeny.coreCalls == 0)
            }
            let explicitAllow = ClosureSupplementalAccess(allowed: true)
            try await withClosureListener(server, security: .loopbackProtected(explicitAllow)) { endpoint, _ in
                // Method permission alone cannot bypass the catalog scope.
                let denied = try await supplementalRequest(http, endpoint, token: "reader-fixture")
                #expect(denied.status == 403 && effects.count == 0)
                let allowed = try await supplementalRequest(http, endpoint, token: "writer-fixture")
                let decoded = try WireCodec.parse(Array(allowed.body), limits: .balanced).result
                #expect(allowed.status == 200 && effects.count == 1)
                #expect(decoded.objectValue?["result"]?.objectValue?["resultType"]?.stringValue == closureResult.description)
                #expect(explicitAllow.methods == ["reader:com.example/local-closure/run", "writer:com.example/local-closure/run"])
                #expect(explicitAllow.scopeCalls == 2 && explicitAllow.coreCalls == 0)
            }
        }
        let activity = await server.activity
        #expect(activity.active == 0 && activity.requests == 0 && activity.subscriptions == 0)
    }

    @Test func developmentModeRefusesCredentialsBeforeProviderEffects() async throws {
        let effects = LocalWrites(), server = try await localServer(effects)
        try await withLocalClient { http in
            try await withClosureListener(server, security: .loopbackDevelopment(LocalAccess.writer)) { endpoint, _ in
                let denied = try await localRequest(http, endpoint, method: "tools/call", name: "write",
                    headers: [("Authorization", "Bearer writer-fixture")])
                #expect(denied.status == 403 && denied.body.isEmpty && effects.count == 0)
                let control = try await localRequest(http, endpoint, method: "tools/call", name: "write")
                #expect(control.status == 200 && effects.count == 1)
            }
        }
        let activity = await server.activity
        #expect(activity.active == 0 && activity.requests == 0 && activity.subscriptions == 0)
    }

    @Test func pinnedLocalClientDoesNotFollowRedirectOrForwardBearer() async throws {
        try await withLocalClient { http in
            try await withClosureRedirectServer { destination, sink in
                // Positive observation control: the destination is reachable
                // and records an ordinary request, not just Bearer requests.
                let response = try await http.execute(HTTPClientRequest(url: destination.absoluteString), timeout: .seconds(10))
                _ = try await response.body.collect(upTo: 64)
                #expect(response.status.code == 200 && sink.all == [nil])
                try await withClosureRedirectServer(destination: destination) { origin, source in
                    let transport = HTTPClientTransport(endpoint: origin, client: http,
                        timeout: .seconds(10), authorization: PinnedLocalAuthorizer(endpoint: origin, token: "redirect-fixture"))
                    let request = OutgoingRequest(id: try RequestID(.number(JSONNumber(integer: 1))), method: "tools/list",
                        name: nil, body: Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8))
                    let frames = Mutex(0)
                    do {
                        try await transport.exchange(request) { _ in frames.withLock { $0 += 1 } }
                        Issue.record("Redirect was accepted as an MCP response")
                    } catch let error as HTTPClientTransportError {
                        #expect(error == .status(307))
                    }
                    #expect(source.all == ["Bearer redirect-fixture"])
                    #expect(sink.all == [nil] && frames.withLock { $0 } == 0)
                }
            }
        }
    }
}
