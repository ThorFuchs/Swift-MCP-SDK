// SPDX-License-Identifier: Apache-2.0
import JSON
import MCPProtocol

/// A resource definition paired with host-supplied execution behavior.
///
/// The catalog prepares and validates the definition before dispatch. Scopes and
/// client features restrict when the handler can be used; constructing this value
/// does not authenticate a caller or execute the handler.
public struct ResourceProvider: Sendable {
    /// The wire definition advertised for this resource.
    public let definition: JSON
    /// Scopes required of the host-supplied verified principal.
    public let requiredScopes: Set<ScalarText>
    /// Client features required for this registration.
    public let requiredFeatures: Set<ClientFeature>
    let continuation: MultiRoundProvider?
    let handler: ProviderHandler
    /// Typed complete resource output. The host supplies the explicit definition
    /// and a complete result shape; ordinary wire validation still applies.
    public static func typed<Output: Encodable & Sendable>(definition: JSON, requiredScopes: Set<ScalarText> = [],
        requiredFeatures: Set<ClientFeature> = [], handler: @escaping @Sendable (String, RequestContext) async throws -> Output) -> Self {
        .init(definition: definition, requiredScopes: requiredScopes, requiredFeatures: requiredFeatures) { input, context in
            guard case .value(let raw) = input, let uri = raw.stringValue else { throw CoreFailure.invalidInput }
            try context.checkCancellation()
            return try await TypedProviderAdapter.encode(handler(uri, context), context: context)
        }
    }
    /// Registers a multi-round provider with its definition and requirements.
    ///
    /// - Parameters:
    ///   - definition: Wire definition prepared by the catalog.
    ///   - requiredScopes: Scopes needed to invoke the provider.
    ///   - requiredFeatures: Required client capabilities.
    ///   - rounds: Host callbacks and policy for multi-round execution.
    public init(definition: JSON, requiredScopes: Set<ScalarText> = [], requiredFeatures: Set<ClientFeature> = [], rounds: MultiRoundProvider) {
        self.definition = definition; self.requiredScopes = requiredScopes; self.requiredFeatures = requiredFeatures
        self.continuation = rounds; self.handler = { _, _ in throw CoreFailure.invalidOutput }
    }
    /// Registers a single-round asynchronous provider.
    ///
    /// - Parameters:
    ///   - definition: Wire definition prepared by the catalog.
    ///   - requiredScopes: Scopes needed to invoke the provider.
    ///   - requiredFeatures: Required client capabilities.
    ///   - handler: Cooperative host callback receiving input and request context.
    public init(definition: JSON, requiredScopes: Set<ScalarText> = [], requiredFeatures: Set<ClientFeature> = [], handler: @escaping ProviderHandler) {
        self.definition = definition; self.requiredScopes = requiredScopes; self.requiredFeatures = requiredFeatures; self.handler = handler; self.continuation = nil
    }
}
/// A resource-template definition and a host-supplied URI matcher.
///
/// Matching is an asynchronous callback, not automatic RFC 6570 expansion.
/// Both matching and handling must cooperate with the request context.
public struct ResourceTemplateProvider: Sendable {
    /// The template wire definition advertised by the catalog.
    public let definition: JSON
    /// Scopes required of the verified principal.
    public let requiredScopes: Set<ScalarText>
    /// Client features required for this provider.
    public let requiredFeatures: Set<ClientFeature>
    /// URI matching is a host callback; RFC6570 expansion is a separate API.
    /// The callback must cooperate with RequestContext cancellation/budgets.
    let matches: @Sendable (String, RequestContext) async throws -> Bool
    let continuation: MultiRoundProvider?
    let handler: ProviderHandler
    /// Typed complete result for an explicitly matched template URI.
    public static func typed<Output: Encodable & Sendable>(definition: JSON, requiredScopes: Set<ScalarText> = [],
        requiredFeatures: Set<ClientFeature> = [], matches: @escaping @Sendable (String, RequestContext) async throws -> Bool,
        handler: @escaping @Sendable (String, RequestContext) async throws -> Output) -> Self {
        .init(definition: definition, requiredScopes: requiredScopes, requiredFeatures: requiredFeatures, matches: matches) { input, context in
            guard case .value(let raw) = input, let uri = raw.stringValue else { throw CoreFailure.invalidInput }
            try context.checkCancellation()
            return try await TypedProviderAdapter.encode(handler(uri, context), context: context)
        }
    }
    /// Registers a matcher and multi-round resource handler.
    ///
    /// The matcher receives a URI and request context; the host owns its matching
    /// policy and must honor cancellation and resource limits.
    public init(definition: JSON, requiredScopes: Set<ScalarText> = [], requiredFeatures: Set<ClientFeature> = [],
        matches: @escaping @Sendable (String, RequestContext) async throws -> Bool, rounds: MultiRoundProvider) {
        self.definition = definition; self.requiredScopes = requiredScopes; self.requiredFeatures = requiredFeatures
        self.matches = matches; self.continuation = rounds; self.handler = { _, _ in throw CoreFailure.invalidOutput }
    }
    /// Registers a matcher and single-round resource handler.
    ///
    /// The matcher receives the requested URI and request context. The handler
    /// receives the matched URI as presence-aware JSON input.
    public init(definition: JSON, requiredScopes: Set<ScalarText> = [], requiredFeatures: Set<ClientFeature> = [],
        matches: @escaping @Sendable (String, RequestContext) async throws -> Bool, handler: @escaping ProviderHandler) {
        self.definition = definition; self.requiredScopes = requiredScopes; self.requiredFeatures = requiredFeatures
        self.matches = matches; self.handler = handler; self.continuation = nil
    }
}
