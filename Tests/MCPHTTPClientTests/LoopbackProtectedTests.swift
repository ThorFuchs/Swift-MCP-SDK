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
