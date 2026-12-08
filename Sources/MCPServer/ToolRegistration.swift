// SPDX-License-Identifier: Apache-2.0
import JSON
import MCPProtocol

/// Client capabilities that a provider can require before invocation.
///
/// The cases distinguish sampling, sampling tools or context, roots, and form
/// or URL elicitation. A declaration does not itself grant authority.
public enum ClientFeature: String, Sendable, Hashable, CaseIterable {
    case sampling, samplingTools, samplingContext, roots, elicitationForm, elicitationURL
    var path: [String] {
        switch self {
        case .sampling: ["sampling"]
        case .samplingTools: ["sampling", "tools"]
        case .samplingContext: ["sampling", "context"]
        case .roots: ["roots"]
        case .elicitationForm: ["elicitation", "form"]
        case .elicitationURL: ["elicitation", "url"]
        }
    }
}
/// An asynchronous host callback receiving presence-aware input and request context.
///
/// The callback must cooperate with cancellation and return a result of the
/// shape required for its registered operation. Errors propagate through dispatch.
public typealias ProviderHandler = @Sendable (JSONPresence<JSON>, RequestContext) async throws -> JSON
/// A tool definition paired with host-supplied execution behavior.
///
/// The catalog prepares and validates the definition before dispatch. Scopes and
/// client features restrict when the handler can be used; constructing this value
/// does not authenticate a caller or execute the handler.
public struct ToolRegistration: Sendable {
    /// The wire definition advertised for this tool.
    public let definition: JSON
    /// Scopes required of the host-supplied verified principal.
    public let requiredScopes: Set<ScalarText>
    /// Client features required for this registration.
    public let requiredFeatures: Set<ClientFeature>
    let continuation: MultiRoundProvider?
    let handler: ProviderHandler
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
    /// Typed arguments use the upstream bounded native coder after schema
    /// validation. Typed structured results are checked against outputSchema.
    public static func typed<Input: Decodable & Sendable, Output: Encodable & Sendable>(
        definition: JSON, input: Input.Type, requiredScopes: Set<ScalarText> = [],
        requiredFeatures: Set<ClientFeature> = [],
        handler: @escaping @Sendable (Input, RequestContext) async throws -> Output) -> Self {
        .init(definition: definition, requiredScopes: requiredScopes, requiredFeatures: requiredFeatures) { presence, context in
            let raw: JSON
            switch presence {
            case .absent: raw = try await RuntimeJSON.object([], budget: context.budget)
            case .null: raw = .null
            case .value(let value): raw = value
            }
            let input = try await context.budget.performJSON { try JSONValueDecoder(options: .init(limits: $0)).decodeWithReport(Input.self, from: raw) }
            let output = try await handler(input, context)
            try context.checkCancellation()
            let structured = try await context.budget.performJSON { try JSONValueEncoder(options: .init(limits: $0)).encodeWithReport(output) }
            return try await RuntimeJSON.object([.init("resultType", value: .string("complete")),
                .init("content", value: .array([])), .init("structuredContent", value: structured)], budget: context.budget)
        }
    }
}
