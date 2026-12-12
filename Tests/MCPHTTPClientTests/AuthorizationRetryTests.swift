// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPClient
@testable import MCPHTTPClient
import MCPProtocol
import NIOCore
import NIOHTTP1
import NIOPosix

/// The `Authorization` values of every request the challenge server received.
private final class Received: Sendable {
    private let values = Mutex<[String?]>([])
    func append(_ value: String?) { values.withLock { $0.append(value) } }
    var all: [String?] { values.withLock { $0 } }
}

/// Answers `401` with a Bearer challenge, `403 insufficient_scope` for `Bearer weak` and `200`
/// for `Bearer good`; one request per connection.
private func withChallengeServer(_ body: (URL, Received) async throws -> Void) async throws {
    let server = try await ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
        .bind(host: "127.0.0.1", port: 0) { channel in
            channel.eventLoop.makeCompletedFuture {
                try channel.pipeline.syncOperations.configureHTTPServerPipeline()
                return try NIOAsyncChannel<HTTPServerRequestPart, HTTPServerResponsePart>(wrappingChannelSynchronously: channel)
            }
        }
    let port = try #require(server.channel.localAddress?.port)
    let received = Received()
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask {
            try await server.executeThenClose { connections in
                for try await connection in connections { try? await respond(on: connection, received) }
            }
        }
        defer { group.cancelAll() }
        try await body(try #require(URL(string: "http://127.0.0.1:\(port)/mcp")), received)
    }
}

private func respond(on connection: NIOAsyncChannel<HTTPServerRequestPart, HTTPServerResponsePart>, _ received: Received) async throws {
    try await connection.executeThenClose { inbound, outbound in
        var authorization: String?
        for try await part in inbound {
            if case .head(let head) = part { authorization = head.headers.first(name: "Authorization") }
            guard case .end = part else { continue }
            received.append(authorization)
            var headers = HTTPHeaders([("Connection", "close"), ("Content-Type", "application/json")])
            let status: HTTPResponseStatus
            let body: String
            if authorization == "Bearer good" {
                status = .ok; body = #"{"jsonrpc":"2.0","id":1,"result":{}}"#
            } else if authorization == "Bearer weak" {
                status = .forbidden; body = #"{"error":"insufficient_scope"}"#
                headers.add(name: "WWW-Authenticate", value: #"Bearer error="insufficient_scope", scope="write""#)
            } else {
                status = .unauthorized; body = #"{"error":"invalid_token"}"#
                headers.add(name: "WWW-Authenticate", value: #"Bearer error="invalid_token", resource_metadata="http://127.0.0.1/prm""#)
            }
            headers.add(name: "Content-Length", value: "\(body.utf8.count)")
            try await outbound.write(.head(HTTPResponseHead(version: .http1_1, status: status, headers: headers)))
            try await outbound.write(.body(.byteBuffer(ByteBuffer(string: body))))
            try await outbound.write(.end(nil))
            return
        }
    }
}

/// Hands out `tokens` one per challenge; records the challenges.
private actor ScriptedAuthorizer: HTTPClientAuthorizing {
    private var tokens: [String]
    private var current: String?
    private(set) var challenges: [HTTPAuthorizationChallenge] = []
    init(tokens: [String]) { self.tokens = tokens }

    func authorizationHeaders(for endpoint: URL) -> [(name: String, value: String)] {
        current.map { [("Authorization", "Bearer " + $0)] } ?? []
    }
    func handleChallenge(_ challenge: HTTPAuthorizationChallenge) -> Bool {
        challenges.append(challenge)
        guard !tokens.isEmpty else { return false }
        current = tokens.removeFirst()
        return true
    }
}

private func request() throws -> OutgoingRequest {
    OutgoingRequest(id: try RequestID(.number(JSONNumber(integer: 1))), method: "tools/list", name: nil,
                    body: Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8))
}

@Suite struct AuthorizationRetry {
    @Test func aChallengeIsAnsweredAndTheRequestSentOnceMore() async throws {
        try await withChallengeServer { url, received in
            let authorizer = ScriptedAuthorizer(tokens: ["good"])
            let replies = Received()
            try await HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer)
                .exchange(try request()) { replies.append(String(decoding: $0, as: UTF8.self)) }
            #expect(received.all == [nil, "Bearer good"])
            #expect(replies.all == [#"{"jsonrpc":"2.0","id":1,"result":{}}"#])
            let challenge = try #require(await authorizer.challenges.first)
            #expect(challenge.status == 401 && challenge.sentAuthorization == nil && challenge.endpoint == url)
            #expect(challenge.wwwAuthenticate == [#"Bearer error="invalid_token", resource_metadata="http://127.0.0.1/prm""#])
        }
    }

    @Test func aRequestIsRetriedAtMostOnce() async throws {
        try await withChallengeServer { url, received in
            // The second token is rejected as well; the transport gives up instead of looping.
            let authorizer = ScriptedAuthorizer(tokens: ["bad", "good"])
            await #expect(throws: HTTPClientTransportError.status(401)) {
                try await HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer).exchange(try request()) { _ in }
            }
            #expect(received.all == [nil, "Bearer bad"])
            #expect(await authorizer.challenges.map(\.sentAuthorization) == [nil])
        }
    }

    @Test func aStepUpMayFollowAFirstAuthorization() async throws {
        try await withChallengeServer { url, received in
            let authorizer = ScriptedAuthorizer(tokens: ["weak", "good"])
            try await HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer).exchange(try request()) { _ in }
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            #expect(await authorizer.challenges.map(\.status) == [401, 403])
        }
    }

    @Test func noRetryWithoutNewCredentials() async throws {
        try await withChallengeServer { url, received in
            await #expect(throws: HTTPClientTransportError.status(401)) {
                try await HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: ScriptedAuthorizer(tokens: []))
                    .exchange(try request()) { _ in }
            }
            #expect(received.all == [nil])
        }
    }
}


private actor AdmissionRetryAuthorizer: HTTPClientAuthorizing {
    private let budget: ClientIOAdmission
    private var current: String?
    private(set) var beforeHeaders: [ClientIOAdmission.Charge] = []
    private(set) var duringChallenge: [ClientIOAdmission.Charge] = []
    init(budget: ClientIOAdmission) { self.budget = budget }
    func authorizationHeaders(for endpoint: URL) -> [(name: String, value: String)] {
        beforeHeaders.append(budget.snapshot)
        return current.map { [("Authorization", $0)] } ?? []
    }
    func handleChallenge(_ challenge: HTTPAuthorizationChallenge) -> Bool {
        duringChallenge.append(budget.snapshot)
        switch challenge.status {
        case 401: current = "Bearer weak"
        case 403: current = "Bearer good"
        default: return false
        }
        return true
    }
}

@Suite struct HTTPRetryAdmissionCases {
    @Test func stepUpKeepsOuterReservationAndRefundsEveryAttempt() async throws {
        try await withChallengeServer { url, received in
            let outgoing = try request()
            let base = try #require(ClientIOAdmission.Charge.http(body: UInt64(outgoing.body.count), responseLimit: 128))
            let budget = ClientIOAdmission(maximumExchanges: 1, maximumBytes: base.bytes + 1_024, maximumWork: 0)
            let authorizer = AdmissionRetryAuthorizer(budget: budget)
            let transport = HTTPClientTransport(endpoint: url, maximumMessageBytes: 128, timeout: .seconds(10),
                                                authorization: authorizer, admission: budget)
            let delivered = Mutex<[ClientIOAdmission.Charge]>([])
            try await transport.exchange(outgoing) { _ in
                delivered.withLock { $0.append(budget.snapshot) }
            }
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            let entries = await authorizer.beforeHeaders
            let challenges = await authorizer.duringChallenge
            try #require(entries.count == 3 && challenges.count == 2)
            #expect(entries.allSatisfy { $0.exchanges == 1 && $0.bytes > base.bytes && $0.work == 0 })
            #expect(entries[0] == entries[1] && entries[1] == entries[2])
            #expect(challenges[0] == entries[0])
            let added = try #require(ClientIOAdmission.Charge.header(nameBytes: UInt64("Authorization".utf8.count),
                                                                     valueBytes: UInt64("Bearer weak".utf8.count)))
            #expect(challenges[1].bytes == entries[1].bytes + added.bytes)
            let final = delivered.withLock { $0 }
            try #require(final.count == 1)
            #expect(final[0] == challenges[1]) // weak/good have the same encoded length.
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }

    @Test func oversizedAttemptHeaderRefusesBeforeWireAndRefundsEarlierHeaders() async throws {
        try await withChallengeServer { url, received in
            let outgoing = try request()
            let base = try #require(ClientIOAdmission.Charge.http(body: UInt64(outgoing.body.count), responseLimit: 128))
            let budget = ClientIOAdmission(maximumExchanges: 1, maximumBytes: base.bytes + 1_024, maximumWork: 0)
            let callbacks = Mutex(0)
            let transport = HTTPClientTransport(endpoint: url, maximumMessageBytes: 128, timeout: .seconds(10),
                                                admission: budget, headers: {
                let first = callbacks.withLock { count in count += 1; return count == 1 }
                if first { return [("Authorization", "Bearer good"), ("X-Oversized", String(repeating: "x", count: 4_096))] }
                return [("Authorization", "Bearer good")]
            })
            await #expect(throws: ClientError.invalidResponse("HTTP exchange admission limit exceeded")) {
                try await transport.exchange(outgoing) { _ in Issue.record("refused request reached receiver") }
            }
            #expect(received.all.isEmpty)
            #expect(budget.snapshot == .init(exchanges: 0))
            try await transport.exchange(outgoing) { _ in }
            #expect(received.all == ["Bearer good"])
            #expect(callbacks.withLock { $0 } == 2)
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }
}


private actor LifetimeRetryAuthorizer: HTTPClientAuthorizing, HTTPAuthorizationLifetimeReporting {
    nonisolated let authorizationLifetime = HTTPAuthorizationLifetime()
    private var current: String?
    private let revokeOnChallenge: Bool
    init(revokeOnChallenge: Bool) { self.revokeOnChallenge = revokeOnChallenge }
    func authorizationHeaders(for endpoint: URL) -> [(name: String, value: String)] {
        current.map { [("Authorization", $0)] } ?? []
    }
    func handleChallenge(_ challenge: HTTPAuthorizationChallenge) -> Bool {
        if revokeOnChallenge {
            current = "Bearer good"
            authorizationLifetime.invalidate()
        } else {
            current = challenge.status == 401 ? "Bearer weak" : "Bearer good"
        }
        return true
    }
}

@Suite struct HTTPAuthorizationRetirementCases {
    @Test func retirementInsideChallengePreventsRetryOnOldTransportAndCopies() async throws {
        try await withChallengeServer { url, received in
            let authorizer = LifetimeRetryAuthorizer(revokeOnChallenge: true)
            let budget = ClientIOAdmission.httpDefault()
            let old = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer, admission: budget)
            let copy = old
            await #expect(throws: CancellationError.self) {
                try await old.exchange(try request()) { _ in Issue.record("retired response delivered") }
            }
            #expect(received.all == [nil])
            #expect(budget.snapshot == .init(exchanges: 0))
            await #expect(throws: CancellationError.self) {
                try await copy.exchange(try request()) { _ in Issue.record("retired copy delivered") }
            }
            #expect(received.all == [nil])
            let fresh = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer, admission: budget)
            let replies = Received()
            try await fresh.exchange(try request()) { replies.append(String(decoding: $0, as: UTF8.self)) }
            #expect(received.all == [nil, "Bearer good"])
            #expect(replies.all == [#"{"jsonrpc":"2.0","id":1,"result":{}}"#])
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }

    @Test func unchangedLocalLifetimePreservesInitialChallengeAndStepUp() async throws {
        try await withChallengeServer { url, received in
            let authorizer = LifetimeRetryAuthorizer(revokeOnChallenge: false)
            let transport = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer)
            let replies = Received()
            try await transport.exchange(try request()) { replies.append(String(decoding: $0, as: UTF8.self)) }
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            #expect(replies.all == [#"{"jsonrpc":"2.0","id":1,"result":{}}"#])
            try transport.checkClientLifetime()
        }
    }

    @Test func retirementDuringReceiverDoesNotReportExchangeSuccess() async throws {
        try await withChallengeServer { url, received in
            let authorizer = LifetimeRetryAuthorizer(revokeOnChallenge: false)
            let budget = ClientIOAdmission.httpDefault()
            let transport = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer, admission: budget)
            let delivered = Mutex(0)
            await #expect(throws: CancellationError.self) {
                try await transport.exchange(try request()) { _ in
                    delivered.withLock { $0 += 1 }
                    authorizer.authorizationLifetime.invalidate()
                }
            }
            #expect(delivered.withLock { $0 } == 1)
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }
}


@Suite struct EffectiveAuthorityLifetimeCases {
    @Test func bootstrapInvalidatesOldAttemptsWithoutRetiringBindingUntilResponse() throws {
        let owner = HTTPAuthorizationLifetime()
        let binding = owner.bind()
        let concurrent = owner.bind()
        let anonymous = try binding.attempt()
        let otherAnonymous = try concurrent.attempt()
        let change = owner.beginCredentialChange()
        #expect(throws: CancellationError.self) { try binding.check() }
        #expect(throws: CancellationError.self) { try anonymous.admitResponse() }
        owner.finishCredentialChange(change)
        try binding.check()
        try concurrent.check()
        #expect(throws: CancellationError.self) { try anonymous.admitResponse() }
        #expect(throws: CancellationError.self) { try otherAnonymous.check() }
        let authenticated = try binding.attempt()
        try authenticated.admitResponse()
        let stepUp = owner.beginCredentialChange()
        let fresh = owner.bind()
        #expect(throws: CancellationError.self) { try fresh.check() }
        owner.finishCredentialChange(stepUp)
        #expect(throws: CancellationError.self) { try binding.check() }
        #expect(throws: CancellationError.self) { try concurrent.check() }
        #expect(throws: CancellationError.self) { try authenticated.check() }
        try fresh.attempt().admitResponse()
    }

    @Test func staleTransitionCompletionCannotUndoSignOutOrNewTransition() throws {
        let owner = HTTPAuthorizationLifetime()
        let first = owner.bind()
        let oldChange = owner.beginCredentialChange()
        owner.invalidate()
        let newChange = owner.beginCredentialChange()
        let second = owner.bind()
        owner.finishCredentialChange(oldChange)
        #expect(throws: CancellationError.self) { try second.check() }
        owner.finishCredentialChange(newChange)
        try second.check()
        #expect(throws: CancellationError.self) { try first.check() }
    }

    @Test func establishedTransportCannotReplayAfterAuthorizerChangesContext() async throws {
        try await withChallengeServer { url, received in
            let authorizer = LifetimeRetryAuthorizer(revokeOnChallenge: false)
            let transport = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer)
            try await transport.exchange(try request()) { _ in }
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            let change = authorizer.authorizationLifetime.beginCredentialChange()
            authorizer.authorizationLifetime.finishCredentialChange(change)
            await #expect(throws: CancellationError.self) {
                try await transport.exchange(try request()) { _ in Issue.record("old context delivered") }
            }
            #expect(received.all == [nil, "Bearer weak", "Bearer good"])
            let fresh = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer)
            try await fresh.exchange(try request()) { _ in }
            #expect(received.all == [nil, "Bearer weak", "Bearer good", "Bearer good"])
        }
    }
}


private actor EstablishedStepUpProbe: HTTPClientAuthorizing, HTTPAuthorizationLifetimeReporting {
    nonisolated let authorizationLifetime = HTTPAuthorizationLifetime()
    private var token = "Bearer good"
    private(set) var changes = 0

    func demandStepUp() { token = "Bearer weak" }
    func authorizationHeaders(for endpoint: URL) -> [(name: String, value: String)] {
        [("Authorization", token)]
    }
    func handleChallenge(_ challenge: HTTPAuthorizationChallenge) -> Bool {
        guard challenge.status == 403 else { return false }
        let transition = authorizationLifetime.beginCredentialChange()
        token = "Bearer good"
        changes += 1
        authorizationLifetime.finishCredentialChange(transition)
        return true
    }
}

@Suite struct EstablishedStepUpWireCases {
    @Test func establishedChallengeObtainsCredentialsButDoesNotReplayApplicationRequest() async throws {
        try await withChallengeServer { url, received in
            let authorizer = EstablishedStepUpProbe()
            let budget = ClientIOAdmission.httpDefault()
            let old = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer, admission: budget)
            try await old.exchange(try request()) { _ in }
            await authorizer.demandStepUp()
            await #expect(throws: CancellationError.self) {
                try await old.exchange(try request()) { _ in Issue.record("stale context delivered") }
            }
            #expect(received.all == ["Bearer good", "Bearer weak"])
            #expect(await authorizer.changes == 1)
            #expect(budget.snapshot == .init(exchanges: 0))
            let fresh = HTTPClientTransport(endpoint: url, timeout: .seconds(10), authorization: authorizer, admission: budget)
            try await fresh.exchange(try request()) { _ in }
            #expect(received.all == ["Bearer good", "Bearer weak", "Bearer good"])
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }
}


@Suite struct HTTPRequestIDBoundaryCases {
    @Test func fractionalMetadataIDRefusesBeforeHeadersOrNetwork() async throws {
        try await withChallengeServer { url, received in
            let headers = Mutex(0)
            let transport = HTTPClientTransport(endpoint: url, timeout: .seconds(10), headers: {
                headers.withLock { $0 += 1 }
                return [("Authorization", "Bearer good")]
            })
            let canonical = try request()
            let fraction = try #require(JSONParser().parse("1.25").numberValue)
            let bad = OutgoingRequest(id: .integer(fraction), method: canonical.method, name: canonical.name, body: canonical.body)
            await #expect(throws: WireFailure.invalidRequest) {
                try await transport.exchange(bad) { _ in Issue.record("invalid ID delivered") }
            }
            #expect(received.all.isEmpty)
            #expect(headers.withLock { $0 } == 0)
            try await transport.exchange(canonical) { _ in }
            #expect(received.all == ["Bearer good"])
            #expect(headers.withLock { $0 } == 1)
        }
    }
}
