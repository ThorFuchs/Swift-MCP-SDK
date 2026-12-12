// SPDX-License-Identifier: Apache-2.0
import AsyncHTTPClient
import Foundation
import MCPHTTPClient

/// OAuth 2.1 authorization for one MCP endpoint (ADR-0006, slices A1–A5).
///
/// Give it to `HTTPClientTransport(endpoint:authorization:)`. On `401` it reads the protected
/// resource metadata again: while the authorization server is unchanged it refreshes the token
/// when it can; otherwise, and after a change of authorization server, it identifies the client
/// with that server (pre-registered, client ID metadata document or dynamic registration; never
/// reusing another server's credentials), runs the authorization code flow with PKCE `S256`,
/// `state`, `resource` and `iss` checks through the host's user agent, and sends the token as
/// `Authorization: Bearer`. On `403 insufficient_scope` it re-authorizes with the union of the
/// scopes it already asked for and the challenged ones, within `maximumStepUps`. With a
/// `TokenStore`, tokens and the client identity survive restarts. Concurrent challenges share
/// one flow. Once an SDK HTTP transport admits a non-challenge response,
/// interactive reauthorization, issuer/resource migration or an explicit changed
/// or previously unknown scope report on refresh retires its old bindings. New
/// credentials remain available to a fresh transport and Client; old calls are
/// not automatically replayed. A same-grant refresh trusts OAuth grant semantics,
/// not a decoded access-token subject. The host must replace the owner on any
/// additional known effective-authority change.
public actor OAuthClient: HTTPClientAuthorizing {
    public let endpoint: URL
    public nonisolated let configuration: OAuthClientConfiguration
    private let userAgent: any AuthorizationUserAgent
    private let http: any AuthorizationHTTP
    private let tokenStore: (any TokenStore)?
    private let now: @Sendable () -> ContinuousClock.Instant

    /// The authorization server and client the current tokens belong to. The metadata is
    /// fetched lazily after a restore from the token store.
    private struct Session: Sendable {
        let issuer: String
        let resource: String
        let client: ResolvedClient
        var server: AuthorizationServerMetadata?
    }

    private var session: Session?
    private var token: AccessToken?
    private var expiry: ContinuousClock.Instant?
    /// The scopes the current token was requested with.
    private var requestedScopes: [String] = []
    private var stepUps = 0
    /// Client identities per issuer; never used with another issuer.
    private var clients: [String: ResolvedClient] = [:]
    private var restored = false
    private var authorizingGeneration: UUID?
    private var authorizing: Bool { authorizingGeneration != nil }
    private var waiters: [CheckedContinuation<Void, Never>] = []

    // Revocation is an actor-owned lifetime, not a raw access-token identity.
    // These tickets are local invalidation only; they do not prove an OAuth
    // subject or an effective authorization scope to the MCP client.
    package nonisolated let authorizationLifetime = HTTPAuthorizationLifetime()
    // Flow cancellation is distinct from transport authority retirement: a
    // successful reauthorization may publish credentials for a successor.
    private var lifetimeGeneration = UUID()
    // Only token-endpoint reported scopes are known here. Persisted requested
    // scopes are not evidence of the grants an older token actually received.
    private var reportedScopes: Set<String>?
    private var signingOut = false
    private var storeMutationActive = false
    private var storeMutationCompletion: CheckedContinuation<Void, Never>?

    private func requireCurrent(_ generation: UUID) throws {
        guard generation == lifetimeGeneration, !signingOut else { throw CancellationError() }
    }

    private func beginStoreMutation(_ generation: UUID) throws {
        try requireCurrent(generation)
        precondition(!storeMutationActive)
        storeMutationActive = true
    }

    private func finishStoreMutation() {
        storeMutationActive = false
        let completion = storeMutationCompletion
        storeMutationCompletion = nil
        completion?.resume()
    }

    /// Refresh this long before the token expires.
    static let refreshMargin: Duration = .seconds(30)

    /// - Parameters:
    ///   - endpoint: the MCP endpoint, the same URL the transport uses.
    ///   - tokenStore: host persistence for tokens and the client identity; nil keeps them in memory.
    ///   - client: used for metadata, registration and token requests; the caller owns it.
    public init(endpoint: URL, configuration: OAuthClientConfiguration, userAgent: any AuthorizationUserAgent,
                tokenStore: (any TokenStore)? = nil, client: HTTPClient = .shared) {
        self.init(endpoint: endpoint, configuration: configuration, userAgent: userAgent, tokenStore: tokenStore,
                  http: AsyncHTTPClientExchange(client: client, timeout: configuration.timeout))
    }

    init(endpoint: URL, configuration: OAuthClientConfiguration, userAgent: any AuthorizationUserAgent, tokenStore: (any TokenStore)? = nil,
         http: any AuthorizationHTTP, now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }) {
        self.endpoint = endpoint; self.configuration = configuration; self.userAgent = userAgent
        self.tokenStore = tokenStore; self.http = http; self.now = now
    }

    /// Whether the client currently holds an access token.
    public var isAuthorized: Bool { token != nil }

    /// Invalidates the current authorization lifetime immediately and deletes its stored tokens.
    /// A suspended prior flow cannot publish credentials after sign-out. Deletion waits for
    /// an already-started store mutation, not for the user-agent callback. Store failures
    /// propagate; this is local sign-out, not authorization-server token revocation.
    /// Concurrent sign-out attempts and attempts overlapping deletion are cancelled locally.
    /// Existing SDK HTTP transports and their Clients are retired; construct a
    /// new transport and Client for a new authorization lifetime.
    public func signOut() async throws {
        guard !signingOut else { throw CancellationError() }
        signingOut = true
        lifetimeGeneration = UUID()
        authorizationLifetime.invalidate()
        reportedScopes = nil
        defer { signingOut = false }
        token = nil; expiry = nil; requestedScopes = []; stepUps = 0; session = nil; restored = true

        if storeMutationActive {
            // Finish any already-admitted save/delete before the final delete.
            // No new store mutation can enter while signingOut is true.
            await withCheckedContinuation { storeMutationCompletion = $0 }
        }
        try await tokenStore?.delete(endpoint: endpoint)
    }

    public func authorizationHeaders(for endpoint: URL) async throws -> [(name: String, value: String)] {
        guard endpoint == self.endpoint else { return [] }
        let generation = lifetimeGeneration
        try await prepareHeaders(generation: generation)
        try requireCurrent(generation)
        try Task.checkCancellation()
        return currentHeaders()
    }

    private func currentHeaders() -> [(name: String, value: String)] {
        guard let token else { return [] }
        return [("Authorization", "Bearer " + token.value)]
    }

    private func prepareHeaders(generation: UUID) async throws {
        try requireCurrent(generation)
        try await restoreIfNeeded(generation: generation)
        try requireCurrent(generation)
        // A remote refresh rejection may retain the old token, but persistence
        // errors must reach the caller rather than silently desynchronizing storage.
        if let expiry, now() >= expiry - Self.refreshMargin, token?.refreshToken != nil, !authorizing {
            _ = try await exclusively(generation: generation) { try await self.refreshed(generation: generation) }
        }
    }

    package func boundAuthorizationHeaders(for endpoint: URL, binding: HTTPAuthorizationLifetime.Binding) async throws -> HTTPBoundAuthorizationHeaders {
        try binding.check()
        let generation = lifetimeGeneration
        guard endpoint == self.endpoint else {
            // A bound OAuth transport must use the endpoint of its authorizer.
            throw CancellationError()
        }
        try await prepareHeaders(generation: generation)
        try requireCurrent(generation)
        try Task.checkCancellation()
        // Never dispatch anonymously in the gap between migration deletion and
        // new credentials. Stamp and read the header without actor suspension.
        guard !authorizing || token != nil else { throw CancellationError() }
        return .init(headers: currentHeaders(), attempt: try binding.attempt())
    }

    package func boundHandleChallenge(_ challenge: HTTPAuthorizationChallenge, attempt: HTTPAuthorizationLifetime.Attempt) async throws -> Bool {
        try await handleChallenge(challenge, attempt: attempt)
    }

    public func handleChallenge(_ challenge: HTTPAuthorizationChallenge) async throws -> Bool {
        try await handleChallenge(challenge, attempt: nil)
    }

    private func handleChallenge(_ challenge: HTTPAuthorizationChallenge, attempt: HTTPAuthorizationLifetime.Attempt?) async throws -> Bool {
        guard challenge.endpoint == endpoint else { return false }
        try attempt?.check()
        let generation = lifetimeGeneration
        try requireCurrent(generation)
        try await restoreIfNeeded(generation: generation)
        try requireCurrent(generation)
        try attempt?.check()
        try Task.checkCancellation()
        let parameters = BearerChallenge.parameters(challenge.wwwAuthenticate) ?? [:]
        switch challenge.status {
        case 401:
            if hasNewerToken(than: challenge) { return true }
            if let active = authorizingGeneration {
                guard active == generation else { throw CancellationError() }
                await waitForAuthorization()
                try requireCurrent(generation)
                try Task.checkCancellation()
                return hasNewerToken(than: challenge)
            }
            return try await exclusively(generation: generation, attempt: attempt) {
                let resource = try await self.protectedResource(hint: parameters["resource_metadata"], generation: generation)
                if try await self.refreshedIfSameServer(resource, generation: generation) { return true }
                try await self.authorize(resource: resource, parameters: parameters, scopes: nil, generation: generation)
                return true
            }
        case 403:
            guard parameters["error"] == "insufficient_scope" else { return false }
            if hasNewerToken(than: challenge) { return true }
            if let active = authorizingGeneration {
                guard active == generation else { throw CancellationError() }
                await waitForAuthorization()
                try requireCurrent(generation)
                try Task.checkCancellation()
                return hasNewerToken(than: challenge)
            }
            // A step-up only helps when the challenge asks for something not yet requested.
            let challenged = Self.scopes(parameters["scope"])
            guard !challenged.isEmpty, !Set(challenged).isSubset(of: Set(requestedScopes)), stepUps < configuration.maximumStepUps else { return false }
            return try await exclusively(generation: generation, attempt: attempt) {
                try await self.countStepUp(generation: generation)
                let resource = try await self.protectedResource(hint: parameters["resource_metadata"], generation: generation)
                try await self.authorize(resource: resource, parameters: parameters, scopes: await self.union(challenged), generation: generation)
                return true
            }
        default:
            return false
        }
    }

    // MARK: Single flight

    private func exclusively<T: Sendable>(generation: UUID, attempt: HTTPAuthorizationLifetime.Attempt? = nil,
                                           _ body: @Sendable () async throws -> T) async throws -> T {
        try requireCurrent(generation)
        try attempt?.check()
        guard authorizingGeneration == nil else { throw CancellationError() }
        authorizingGeneration = generation
        defer {
            authorizingGeneration = nil
            let resumed = waiters; waiters = []
            for waiter in resumed { waiter.resume() }
        }
        let result = try await body()
        try requireCurrent(generation)
        try Task.checkCancellation()
        return result
    }

    private func waitForAuthorization() async { await withCheckedContinuation { waiters.append($0) } }

    /// A token other than the one the rejected request carried.
    private func hasNewerToken(than challenge: HTTPAuthorizationChallenge) -> Bool {
        guard let token else { return false }
        return challenge.sentAuthorization != "Bearer " + token.value
    }

    private func countStepUp(generation: UUID) throws {
        try requireCurrent(generation)
        stepUps += 1
    }

    private func union(_ challenged: [String]) -> [String] {
        var scopes = requestedScopes
        for scope in challenged where !scopes.contains(scope) { scopes.append(scope) }
        return scopes
    }

    static func scopes(_ text: String?) -> [String] {
        (text ?? "").split(separator: " ").map(String.init).filter { !$0.isEmpty }
    }

    // MARK: Token store

    private func restoreIfNeeded(generation: UUID) async throws {
        try requireCurrent(generation)
        guard !restored else { return }
        // A failed load is retried with the next request.
        let loaded = try await tokenStore?.load(endpoint: endpoint)
        try requireCurrent(generation)
        guard !restored else { return }
        restored = true
        guard let stored = loaded else { return }
        let transition = authorizationLifetime.beginCredentialChange()
        defer { authorizationLifetime.finishCredentialChange(transition) }
        reportedScopes = nil
        let client = ResolvedClient(clientID: stored.clientID, clientSecret: stored.clientSecret, authentication: stored.authentication)
        clients[stored.issuer] = client
        session = Session(issuer: stored.issuer, resource: stored.resource, client: client, server: nil)
        token = AccessToken(value: stored.accessToken, scope: nil, refreshToken: stored.refreshToken, expiresIn: nil)
        requestedScopes = stored.scopes
        expiry = stored.expiresAt.map { now() + .milliseconds(Int64(($0.timeIntervalSinceNow * 1000).rounded())) }
    }

    private func store(_ issued: AccessToken, scopes: [String], generation: UUID) async throws {
        try requireCurrent(generation)
        // Commit the new credentials in memory only after persistence succeeds.
        // Sign-out joins an admitted mutation before its final delete; the old
        // operation must not publish in memory after that invalidation.
        if let tokenStore, let session {
            try beginStoreMutation(generation)
            defer { finishStoreMutation() }
            try await tokenStore.save(StoredAuthorization(issuer: session.issuer, resource: session.resource, clientID: session.client.clientID,
                clientSecret: session.client.clientSecret, authentication: session.client.authentication, accessToken: issued.value,
                refreshToken: issued.refreshToken, scopes: scopes, expiresAt: issued.expiresIn.map { Date().addingTimeInterval(TimeInterval($0)) }),
                endpoint: endpoint)
            try requireCurrent(generation)
        }
        token = issued
        requestedScopes = scopes
        expiry = issued.expiresIn.map { now() + .seconds($0) }
    }

    // MARK: Flows

    private var discovery: Discovery {
        Discovery(http: http, insecureLoopback: configuration.allowsInsecureLoopback, maximumBytes: configuration.maximumDocumentBytes)
    }

    private func protectedResource(hint: String?, generation: UUID) async throws -> ProtectedResourceMetadata {
        try requireCurrent(generation)
        guard URLRules.isAllowed(endpoint, insecureLoopback: configuration.allowsInsecureLoopback) else {
            throw OAuthClientError.insecureURL(endpoint.absoluteString)
        }
        let result = try await discovery.protectedResource(for: endpoint, hint: hint)
        try requireCurrent(generation)
        return result
    }

    /// Refreshes only while the resource still names the authorization server the tokens came
    /// from (SEP-2352); a refresh token is never sent to another server.
    private func refreshedIfSameServer(_ resource: ProtectedResourceMetadata, generation: UUID) async throws -> Bool {
        try requireCurrent(generation)
        guard let session else { return false }
        guard session.issuer.utf8.elementsEqual(resource.authorizationServers[0].utf8),
              session.resource.utf8.elementsEqual(resource.resource.utf8) else {
            // Retire before deleting the old issuer's persisted credentials.
            let transition = authorizationLifetime.beginCredentialChange()
            defer { authorizationLifetime.finishCredentialChange(transition) }
            reportedScopes = nil
            token = nil; expiry = nil; self.session = nil
            if let tokenStore {
                try beginStoreMutation(generation)
                defer { finishStoreMutation() }
                try await tokenStore.delete(endpoint: endpoint)
                try requireCurrent(generation)
            }
            return false
        }
        return try await refreshed(generation: generation)
    }

    /// Uses the refresh token, if any; true when a new access token was stored.
    private func refreshed(generation: UUID) async throws -> Bool {
        try requireCurrent(generation)
        guard let refreshToken = token?.refreshToken, var current = session else { return false }
        if current.server == nil {
            let server: AuthorizationServerMetadata
            do { server = try await discovery.authorizationServer(current.issuer) }
            catch is CancellationError { throw CancellationError() }
            catch { try requireCurrent(generation); return false }
            try requireCurrent(generation)
            current.server = server
            session = current
        }
        guard let server = current.server else { return false }
        let flow = AuthorizationFlow(http: http, configuration: configuration)
        let refreshed: AccessToken
        do {
            refreshed = try await flow.refresh(refreshToken, server: server, client: current.client, resource: current.resource)
        } catch is CancellationError { throw CancellationError() }
        catch { try requireCurrent(generation); return false }
        try requireCurrent(generation)
        let nextReported = refreshed.scope.map { Set(Self.scopes($0)) }
        // Refresh of the same grant may continue when the issuer omits scope
        // (same grant semantics), or explicitly repeats the known scope set.
        // An explicit new/unknown scope report is a conservative discontinuity.
        let transition = nextReported != nil && nextReported != reportedScopes
            ? authorizationLifetime.beginCredentialChange() : nil
        defer { if let transition { authorizationLifetime.finishCredentialChange(transition) } }
        try await store(refreshed, scopes: requestedScopes, generation: generation)
        if let nextReported { reportedScopes = nextReported }
        return true
    }

    private func authorize(resource: ProtectedResourceMetadata, parameters: [String: String], scopes requested: [String]?, generation: UUID) async throws {
        try requireCurrent(generation)
        // Interactive authorization cannot prove the same subject/grants.
        // Keep initial bootstrap possible, but retire already-sealed bindings.
        let transition = authorizationLifetime.beginCredentialChange()
        defer { authorizationLifetime.finishCredentialChange(transition) }
        let server = try await discovery.authorizationServer(resource.authorizationServers[0])
        try requireCurrent(generation)
        let flow = AuthorizationFlow(http: http, configuration: configuration)
        let client: ResolvedClient
        if let known = clients[server.issuer] { client = known }
        else {
            client = try await flow.client(for: server)
            try requireCurrent(generation)
            clients[server.issuer] = client
        }
        session = Session(issuer: server.issuer, resource: resource.resource, client: client, server: server)

        // Scope: the given set (step-up), else the challenge's, else every scope the resource
        // lists, else none; plus offline_access when wanted and offered.
        var scopes = requested ?? Self.scopes(parameters["scope"] ?? resource.scopesSupported?.joined(separator: " "))
        if requested == nil { stepUps = 0 }
        if configuration.requestsOfflineAccess, !scopes.isEmpty, !scopes.contains("offline_access"),
           server.scopesSupported?.contains("offline_access") == true {
            scopes.append("offline_access")
        }
        token = nil; expiry = nil
        try Task.checkCancellation()
        let issued = try await flow.authorize(server: server, client: client, resource: resource.resource,
                                              scope: scopes.isEmpty ? nil : scopes.joined(separator: " "), userAgent: userAgent,
                                              checkCurrent: { try await self.requireCurrent(generation) })
        try requireCurrent(generation)
        try await store(issued, scopes: scopes, generation: generation)
        reportedScopes = issued.scope.map { Set(Self.scopes($0)) }
    }
}

extension OAuthClient: HTTPAuthorizationStamped {}
