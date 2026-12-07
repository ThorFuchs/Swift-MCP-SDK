// SPDX-License-Identifier: Apache-2.0
/// Exact core method inventory from Contracts/method-registry.json.
public enum WireMethod: String, Sendable, CaseIterable {
    /// Discovers server capabilities.
    case discover = "server/discover"
    /// Lists available tools.
    case listTools = "tools/list"
    /// Invokes a tool.
    case callTool = "tools/call"
    /// Lists available resources.
    case listResources = "resources/list"
    /// Lists resource templates.
    case listResourceTemplates = "resources/templates/list"
    /// Reads a resource.
    case readResource = "resources/read"
    /// Lists available prompts.
    case listPrompts = "prompts/list"
    /// Retrieves a prompt.
    case getPrompt = "prompts/get"
    /// Requests completion values.
    case complete = "completion/complete"
    /// Starts the subscriptions/listen operation.
    case listen = "subscriptions/listen"
    /// Identifies the elicitation input-request entry.
    case elicit = "elicitation/create"
    /// Identifies the sampling input-request entry.
    ///
    /// The frozen protocol reference marks this feature deprecated as of
    /// 2026-07-28; this is not a Swift availability or SDK release decision.
    case createMessage = "sampling/createMessage"
    /// Identifies the roots input-request entry.
    ///
    /// The frozen protocol reference marks this feature deprecated as of
    /// 2026-07-28; this is not a Swift availability or SDK release decision.
    case listRoots = "roots/list"
    /// Identifies a cancellation notification.
    case cancelled = "notifications/cancelled"
    /// Identifies a logging-message notification.
    ///
    /// The frozen protocol reference marks this feature deprecated as of
    /// 2026-07-28; this is not a Swift availability or SDK release decision.
    case logMessage = "notifications/message"
    /// Identifies a progress notification.
    case progress = "notifications/progress"
    /// Identifies a prompt-list change notification.
    case promptsChanged = "notifications/prompts/list_changed"
    /// Identifies a resource-list change notification.
    case resourcesChanged = "notifications/resources/list_changed"
    /// Identifies a resource-updated notification.
    case resourceUpdated = "notifications/resources/updated"
    /// Identifies a subscription-acknowledgement notification.
    case acknowledged = "notifications/subscriptions/acknowledged"
    /// Identifies a tool-list change notification.
    case toolsChanged = "notifications/tools/list_changed"

    /// The SDK inventory's classification of a method's message leg.
    public enum Leg: Sendable { case clientRequest, inputRequest, serverNotification }
    /// The SDK inventory label for this method; it is not a general transport-direction guarantee.
    public var leg: Leg {
        switch self {
        case .elicit, .createMessage, .listRoots: .inputRequest
        case .cancelled, .logMessage, .progress, .promptsChanged, .resourcesChanged,
             .resourceUpdated, .acknowledged, .toolsChanged: .serverNotification
        default: .clientRequest
        }
    }
    /// Whether this method is one of the inventory entries permitting an input-required result.
    public var permitsInputRequired: Bool {
        self == .callTool || self == .readResource || self == .getPrompt
    }
    /// Whether the SDK applies cache hints to this method's complete results.
    public var requiresCacheHints: Bool {
        switch self {
        case .discover, .listTools, .listPrompts, .listResources, .listResourceTemplates, .readResource: true
        default: false
        }
    }
    /// The parameter name selected for host mirroring, or nil when this method has none.
    public var mirroredNameField: String? {
        switch self {
        case .callTool, .getPrompt: "name"
        case .readResource: "uri"
        default: nil
        }
    }
}
/// Frozen protocol-version and metadata-key constants used by the wire model.
public enum ProtocolMetadata {
    /// The frozen protocol-version string.
    public static let version = "2026-07-28"
    /// The metadata key for the protocol version.
    public static let protocolVersion = "io.modelcontextprotocol/protocolVersion"
    /// The metadata key for client capabilities.
    public static let clientCapabilities = "io.modelcontextprotocol/clientCapabilities"
    /// The metadata key for client implementation information.
    public static let clientInfo = "io.modelcontextprotocol/clientInfo"
    /// The metadata key for server implementation information.
    public static let serverInfo = "io.modelcontextprotocol/serverInfo"
    /// The metadata key for a subscription identifier.
    public static let subscriptionID = "io.modelcontextprotocol/subscriptionId"
}
