// SPDX-License-Identifier: Apache-2.0
import MCPHTTP
import MCPProtocol
import MCPServer

/// Explicit protected-resource boundary. Hosts select anonymous development
/// separately; missing/invalid credentials never trigger an automatic fallback.
public struct AuthorizationMiddleware: Sendable {
    public enum Failure: Error, Sendable, Equatable {
        case invalidConfiguration, missingToken, invalidRequest, invalidToken, insufficientScope
        public var statusCode: Int {
            switch self { case .invalidRequest: 400; case .insufficientScope: 403; default: 401 }
        }
    }
    private let verifier: any TokenVerifier
    private let resource: ScalarText
    private let issuers: Set<ScalarText>
    private let policy: ScopePolicy
    private let now: @Sendable () -> Int64

    public init(verifier: any TokenVerifier, resource: ScalarText, issuers: Set<ScalarText>,
                policy: ScopePolicy, now: @escaping @Sendable () -> Int64) throws {
        try policy.validateConfiguration()
        guard BearerChallenge.httpsURL(resource.description), !issuers.isEmpty, issuers.count <= 16,
              issuers.allSatisfy({ BearerChallenge.httpsURL($0.description) }) else {
            throw Failure.invalidConfiguration
        }
        self.verifier = verifier
        self.resource = resource
        self.issuers = issuers
        self.policy = policy
        self.now = now
    }
    public func authorize(headers: HeaderFields, method: WireMethod,
                          name: ScalarText? = nil) async throws -> VerifiedPrincipal {
        let principal = try await authenticate(headers:headers)
        try require(principal,method:method,name:name)
        return principal
    }
    public func require(_ principal:VerifiedPrincipal,method:WireMethod,name:ScalarText? = nil) throws {
        guard policy.allows(principal,method:method,name:name) else { throw Failure.insufficientScope }
    }
    public func requiredScopes(method:WireMethod,name:ScalarText? = nil) -> Set<ScalarText> {
        policy.required(method:method,name:name)
    }
    public var supplementalBaselineScopes: Set<ScalarText> { policy.requiredSupplemental() }
    public var resourceIdentity: ScalarText { resource }
    public func authenticate(headers:HeaderFields) async throws -> VerifiedPrincipal {
        try Task.checkCancellation()
        let token: String
        do { token = try HTTPBearerCredentials.token(in: headers) }
        catch HTTPBearerCredentials.Failure.missingToken { throw Failure.missingToken }
        catch HTTPBearerCredentials.Failure.invalidRequest { throw Failure.invalidRequest }
        let verified: VerifiedAccessToken
        do {
            verified = try await verifier.verify(token, forResource: resource)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            throw Failure.invalidToken
        }
        try Task.checkCancellation()
        guard verified.principal.resource == resource,
              issuers.contains(verified.principal.issuer), verified.expiresAtUnixSeconds > now() else {
            throw Failure.invalidToken
        }
        return verified.principal
    }
}
