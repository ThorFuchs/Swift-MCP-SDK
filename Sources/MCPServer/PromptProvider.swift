// SPDX-License-Identifier: Apache-2.0
import JSON
import MCPProtocol

/// A prompt definition paired with host-supplied execution behavior.
///
/// The catalog prepares and validates the definition before dispatch. Scopes and
/// client features restrict when the handler can be used; constructing this value
/// does not authenticate a caller or execute the handler.
public struct PromptProvider: Sendable {
    /// The wire definition advertised for this prompt.
    public let definition: JSON
    /// Scopes required of the host-supplied verified principal.
    public let requiredScopes: Set<ScalarText>
    /// Client features required for this registration.
    public let requiredFeatures: Set<ClientFeature>
    let continuation: MultiRoundProvider?
    let handler: ProviderHandler
    /// Decode prompt arguments with the existing bounded coder and encode the
    /// complete result supplied by the host. Omitted arguments decode from an
    /// empty object; an explicit null remains null and is never substituted.
    public static func typed<Input: Decodable & Sendable, Output: Encodable & Sendable>(definition: JSON,
        input: Input.Type, requiredScopes: Set<ScalarText> = [], requiredFeatures: Set<ClientFeature> = [],
        handler: @escaping @Sendable (Input, RequestContext) async throws -> Output) -> Self {
        .init(definition: definition, requiredScopes: requiredScopes, requiredFeatures: requiredFeatures) { presence, context in
            let decoded = try await TypedProviderAdapter.decode(Input.self, presence: presence, context: context)
            try context.checkCancellation()
            return try await TypedProviderAdapter.encode(handler(decoded, context), context: context)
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
