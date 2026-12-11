// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import JSONSchema
import MCPJSONSchemaAdapter
import MCPProtocol
import Synchronization


/// A client for MCP revision 2026-07-28.
///
/// Every request carries the protocol version and client capabilities in `params._meta`.
/// Responses and notifications are validated against the frozen schema before they reach
/// the caller. When a server answers with `InputRequiredResult`, the configured handlers
/// answer the input requests and the request is resent with `inputResponses` and the
/// opaque `requestState` (MRTR). Requests run concurrently on the calling tasks; cancelling
/// a call cancels its exchange. The client keeps no session and owns no tasks.
/// Concurrent logical operations reserve finite local wire capacity until they
/// return, including input rounds, host callbacks and result validation. Capacity
/// refusal is reported as a local ClientError.invalidResponse before dispatch.
/// A Client over a retired SDK-owned authorization lifetime must be replaced.
/// Hosts remain responsible for keeping custom transports bound to a single
/// effective authorization context, not merely to a stable endpoint.
public actor Client {
    /// Frozen protocol revision emitted in every request.
    public static let protocolVersion = "2026-07-28"

    /// Host-supplied capability declarations, handlers and parsing limits.
    public nonisolated let configuration: ClientConfiguration
    private nonisolated let transport: any ClientTransport
    // Non-retaining wrapper-entry origin, not authenticated identity or a cache key.
    package nonisolated let originIdentity = UUID()
    private let validator = WireValidator()
    private let exchangeAdmission: ClientIOAdmission
    private var nextID: Int? = 1
    // Routing and validation always come from the same observed definition.
    private struct ToolMetadata {
        let headers: ToolHeaders?
        let outputSchema: JSON?
        let rejection: RejectedTool?
        let retainedBytes: UInt64
    }
    private struct ToolListing {
        let nextCursor: String
        let observedNames: Set<ScalarText>
    }
    private var toolMetadata: [ScalarText: ToolMetadata] = [:]
    private var toolListing: ToolListing?
    // Separate inclusive budgets for committed metadata and in-flight pins.
    // These are logical accounting weights, not allocation or RSS measurements.
    private let maximumCatalogEntries: Int
    private let maximumCatalogRetainedBytes: UInt64
    private var catalogRetainedBytes: UInt64 = 0
    private var pinnedCatalogEntries = 0
    private var pinnedCatalogBytes: UInt64 = 0

    struct CatalogRetentionSnapshot: Sendable, Equatable {
        let entries: Int
        let observedNames: Int
        let retainedBytes: UInt64
        let pinnedEntries: Int
        let pinnedBytes: UInt64
    }

    var catalogRetentionSnapshot: CatalogRetentionSnapshot {
        .init(entries: toolMetadata.count, observedNames: toolListing?.observedNames.count ?? 0,
              retainedBytes: catalogRetainedBytes, pinnedEntries: pinnedCatalogEntries,
              pinnedBytes: pinnedCatalogBytes)
    }

    // Opaque local tickets only: never interpret server cursors as generations.
    private var catalogRevision = UUID()
    private var latestListingHead: UUID?
    /// Latest known rejected definitions, one per tool name, ordered by name.
    /// Unvisited names retain their last validated metadata during a partial listing.
    public private(set) var rejectedTools: [RejectedTool] = []

    /// Creates a client over a supplied transport without starting it or discovering the server.
    public init(transport: any ClientTransport, configuration: ClientConfiguration = .init()) {
        self.transport = transport; self.configuration = configuration
        maximumCatalogEntries = 10_000
        maximumCatalogRetainedBytes = 33_554_432
        exchangeAdmission = .coreDefault()
    }

    // Internal policy injection for deterministic boundary witnesses.
    init(transport: any ClientTransport, configuration: ClientConfiguration = .init(),
         maximumCatalogEntries: Int, maximumCatalogRetainedBytes: UInt64 = 33_554_432,
         exchangeAdmission: ClientIOAdmission = .coreDefault(), initialRequestID: Int = 1) {
        precondition((1...10_000).contains(maximumCatalogEntries))
        precondition((1...33_554_432).contains(maximumCatalogRetainedBytes))
        self.transport = transport; self.configuration = configuration
        self.maximumCatalogEntries = maximumCatalogEntries
        self.maximumCatalogRetainedBytes = maximumCatalogRetainedBytes
        self.exchangeAdmission = exchangeAdmission
        precondition(initialRequestID > 0)
        nextID = initialRequestID
    }

    // Check admission, delivery and publication boundaries. Already admitted
    // external transport work and host callbacks cannot be revoked retroactively.
    package nonisolated func checkLifetime() throws {
        try Task.checkCancellation()
        try (transport as? any ClientLifetimeChecking)?.checkClientLifetime()
    }

    private func admitExchange() throws -> ClientIOAdmission.Charge {
        try checkLifetime()
        let limits = configuration.limits
        try limits.validate()
        guard let charge = ClientIOAdmission.Charge.wire(input: limits[.inputBytes],
                  output: limits[.outputBytes], retained: limits[.retainedBytes], work: limits[.workUnits]),
              exchangeAdmission.reserve(charge) else {
            throw ClientError.invalidResponse("client exchange admission limit exceeded")
        }
        return charge
    }

    private func chargeCatalog(_ amount: UInt64, to used: inout UInt64) throws {
        guard amount <= maximumCatalogRetainedBytes - used else {
            throw ClientError.invalidResponse("tool catalog retention limit exceeded")
        }
        used += amount
    }

    // Count each independently retained representation conservatively, even
    // when its underlying Swift storage may be shared. Schema admission uses
    // the existing bounded Swift-JSON read ledger, not encoding or compilation.
    private func metadataWeight(name: String, headers: ToolHeaders?, schema: JSON?,
                                rejection: RejectedTool?) throws -> UInt64 {
        var used: UInt64 = 0
        try chargeCatalog(64, to: &used)
        try chargeCatalog(UInt64(name.utf8.count), to: &used)
        if let headers {
            for declaration in headers.declarations {
                try Task.checkCancellation()
                try chargeCatalog(64, to: &used)
                try chargeCatalog(UInt64(declaration.name.utf8.count), to: &used)
                for component in declaration.path {
                    try Task.checkCancellation()
                    try chargeCatalog(32, to: &used)
                    try chargeCatalog(UInt64(component.utf8.count), to: &used)
                }
            }
        }
        if let schema {
            let report = try schema.readWithReport(limits: configuration.limits) { _ in () }
            try chargeCatalog(report.statistics.peakLogicalRetainedBytes, to: &used)
        }
        if let rejection {
            // Metadata and the separately retained public diagnostics array.
            for _ in 0..<2 {
                try chargeCatalog(64, to: &used)
                try chargeCatalog(UInt64(rejection.name.utf8.count), to: &used)
                try chargeCatalog(UInt64(rejection.reason.utf8.count), to: &used)
            }
        }
        return used
    }

    private func catalogWeight(_ metadata: [ScalarText: ToolMetadata], listing: ToolListing?) throws -> UInt64 {
        guard metadata.count <= maximumCatalogEntries,
              (listing?.observedNames.count ?? 0) <= maximumCatalogEntries else {
            throw ClientError.invalidResponse("tool catalog retention limit exceeded")
        }
        var used: UInt64 = 0
        for value in metadata.values {
            try Task.checkCancellation()
            try chargeCatalog(value.retainedBytes, to: &used)
        }
        if let listing {
            try chargeCatalog(64, to: &used)
            try chargeCatalog(UInt64(listing.nextCursor.utf8.count), to: &used)
            for name in listing.observedNames {
                try Task.checkCancellation()
                try chargeCatalog(32, to: &used)
                try chargeCatalog(UInt64(name.description.utf8.count), to: &used)
            }
        }
        return used
    }

    private func pinMetadata(_ metadata: ToolMetadata?) throws {
        guard let metadata else { return }
        guard pinnedCatalogEntries < maximumCatalogEntries,
              metadata.retainedBytes <= maximumCatalogRetainedBytes - pinnedCatalogBytes else {
            throw ClientError.invalidResponse("tool catalog in-flight retention limit exceeded")
        }
        pinnedCatalogEntries += 1
        pinnedCatalogBytes += metadata.retainedBytes
    }

    private func unpinMetadata(_ metadata: ToolMetadata?) {
        guard let metadata else { return }
        pinnedCatalogEntries -= 1
        pinnedCatalogBytes -= metadata.retainedBytes
    }

    // MARK: Discovery

    /// `server/discover`. Fails with `unsupportedProtocol` when the server does not list 2026-07-28.
    public func discover() async throws -> ServerDescription {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        let result = try await perform("server/discover", definition: .DiscoverResult)
        try checkLifetime()
        guard let object = result.objectValue else { throw ClientError.invalidResponse("discover result") }
        let versions = object["supportedVersions"]?.arrayValue?.compactMap(\.stringValue) ?? []
        guard versions.contains(Self.protocolVersion) else { throw ClientError.unsupportedProtocol(supported: versions) }
        let empty = try JSONObject()
        return ServerDescription(supportedVersions: versions, capabilities: object["capabilities"]?.objectValue ?? empty,
            instructions: object["instructions"]?.stringValue,
            serverInfo: Implementation(object["_meta"]?.objectValue?["io.modelcontextprotocol/serverInfo"]), raw: result)
    }

    // MARK: Tools, resources, prompts

    /// `tools/list`. On transports that mirror tool parameters into headers, tools with
    /// invalid `x-mcp-header` annotations are excluded and recorded in `rejectedTools`.
    /// Successful pages update observed metadata; a completed listing started at nil
    /// retires names not observed in that chain. Failed pages leave metadata intact.
    /// Concurrent superseded pages return their own validated results without changing
    /// call metadata. The committed catalog (including listing and rejection state)
    /// is bounded by 10,000 names and 32 MiB of charged logical bytes. A local
    /// capacity failure throws without publishing any part of the attempted page.
    /// This is a local policy, not a server snapshot or process-memory guarantee.
    public func listTools(cursor: String? = nil) async throws -> Page<Tool> {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        try Task.checkCancellation()
        let revision = catalogRevision
        let head = cursor == nil ? UUID() : nil
        if let head { latestListingHead = head }

        let page = try await page("tools/list", key: "tools", cursor: cursor, definition: .ListToolsResult, Tool.init)
        try checkLifetime()
        // No suspension between observation, admission and commit. Stale
        // responses still return their validated page, but cannot publish state.
        let mayCommit = head.map { latestListingHead == $0 } ?? (catalogRevision == revision)
        var kept: [Tool] = []
        var observations: [ScalarText: ToolMetadata] = [:]
        for tool in page.items {
            try Task.checkCancellation()
            var headers: ToolHeaders?
            var rejection: RejectedTool?
            if transport.mirrorsToolParameters {
                do { headers = try ToolHeaders(inputSchema: tool.inputSchema) }
                catch { rejection = RejectedTool(name: tool.name, reason: String(describing: error)) }
            }
            if rejection == nil { kept.append(tool) }
            if mayCommit {
                let key = ScalarText(tool.name)
                guard observations[key] != nil || observations.count < maximumCatalogEntries else {
                    throw ClientError.invalidResponse("tool catalog retention limit exceeded")
                }
                let weight = try metadataWeight(name: tool.name, headers: headers, schema: tool.outputSchema, rejection: rejection)
                observations[key] = ToolMetadata(headers: headers, outputSchema: tool.outputSchema,
                                                 rejection: rejection, retainedBytes: weight)
            }
        }
        try Task.checkCancellation()
        // A later-started head supersedes earlier heads, even if it fails.
        // A concurrent continuation can only commit against the revision it read.
        if mayCommit {
            var observedNames: Set<ScalarText>?
            if head != nil {
                observedNames = []
            } else if let listing = toolListing, let cursor,
                      ScalarText(cursor) == ScalarText(listing.nextCursor) {
                observedNames = listing.observedNames
            }
            // Stage the proposed post-state before touching any committed value.
            // A complete refresh may retire old entries before capacity admission.
            // Independent or partial pages cannot retire unseen definitions.
            var candidate = toolMetadata
            for (name, metadata) in observations {
                try Task.checkCancellation()
                candidate[name] = metadata
                observedNames?.insert(name)
            }
            let listing: ToolListing?
            if let observedNames {
                if let next = page.nextCursor {
                    listing = ToolListing(nextCursor: next, observedNames: observedNames)
                } else {
                    candidate = candidate.filter { observedNames.contains($0.key) }
                    listing = nil
                }
            } else {
                listing = nil
            }
            let weight = try catalogWeight(candidate, listing: listing)
            let rejections = candidate.values.compactMap(\.rejection).sorted {
                // Preserve the existing name ordering; distinguish canonical-equivalent names.
                if $0.name == $1.name { return $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }
                return $0.name < $1.name
            }
            try checkLifetime()
            toolMetadata = candidate
            toolListing = listing
            rejectedTools = rejections
            catalogRetainedBytes = weight
            catalogRevision = UUID()
        }
        try checkLifetime()
        return Page(items: kept, nextCursor: page.nextCursor, raw: page.raw)
    }

    /// `tools/call`. Input requests are answered by the configured handlers; a result type
    /// an extension defines (for example a task) is returned with that `resultType`.
    public func callTool(_ name: String, arguments: JSON? = nil, onProgress: (@Sendable (Progress) async -> Void)? = nil,
                         onLog: (@Sendable (LogMessage) async -> Void)? = nil) async throws -> ToolResult {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        var params = [JSONMember("name", value: .string(name))]
        if let arguments { params.append(JSONMember("arguments", value: arguments)) }
        // Pin both halves of the same definition for the entire call, including
        // MRTR and callbacks that may reenter this actor and refresh the catalog.
        let metadata = toolMetadata[ScalarText(name)]
        try pinMetadata(metadata)
        defer { unpinMetadata(metadata) }
        let headers = transport.mirrorsToolParameters ? metadata?.headers?.headers(for: arguments) ?? [] : []
        let result = try await perform("tools/call", params: params, name: name, definition: .CallToolResult,
                                       acceptsExtensionResults: true, parameterHeaders: headers, onProgress: onProgress, onLog: onLog)
        try checkLifetime()
        let tool = ToolResult(result)
        // A successful result of a tool with an outputSchema must carry conforming structuredContent.
        if configuration.validatesStructuredContent, tool.resultType == "complete", !tool.isError, let schema = metadata?.outputSchema {
            guard let structured = tool.structuredContent else { throw ClientError.invalidResponse("\(name) result without structuredContent") }
            guard try await validator.conforms(structured, to: schema) else {
                throw ClientError.invalidResponse("structuredContent of \(name) does not match its outputSchema")
            }
        }
        try checkLifetime()
        return tool
    }

    /// Returns a validated resource page; nil starts a listing.
    public func listResources(cursor: String? = nil) async throws -> Page<Resource> {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        return try await page("resources/list", key: "resources", cursor: cursor, definition: .ListResourcesResult, Resource.init)
    }
    /// Returns a validated resource-template page, preserving original URI templates.
    public func listResourceTemplates(cursor: String? = nil) async throws -> Page<ResourceTemplate> {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        return try await page("resources/templates/list", key: "resourceTemplates", cursor: cursor, definition: .ListResourceTemplatesResult, ResourceTemplate.init)
    }
    /// `resources/read`; text entries and decoded binary (`blob`) entries.
    public func readResource(_ uri: String) async throws -> [ResourceContents] {
        try await readResourceResult(uri).contents
    }
    /// Reads the resource once through the same validated exchange as readResource.
    /// Preserves the complete result and exact cache hints. The caller owns cache
    /// freshness, effective authorization context, invalidation and storage policy.
    public func readResourceResult(_ uri: String) async throws -> ResourceReadResult {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        let result = try await perform("resources/read", params: [JSONMember("uri", value: .string(uri))], name: uri, definition: .ReadResourceResult)
        try checkLifetime()
        let view = try ResourceReadResult(result)
        try checkLifetime()
        return view
    }

    /// Returns a validated prompt page; pass the opaque next cursor to continue.
    public func listPrompts(cursor: String? = nil) async throws -> Page<Prompt> {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        return try await page("prompts/list", key: "prompts", cursor: cursor, definition: .ListPromptsResult, Prompt.init)
    }
    /// `prompts/get`.
    public func getPrompt(_ name: String, arguments: [String: String] = [:]) async throws -> PromptResult {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        var params = [JSONMember("name", value: .string(name))]
        if !arguments.isEmpty {
            let members = arguments.sorted { $0.key < $1.key }.map { JSONMember($0.key, value: .string($0.value)) }
            params.append(JSONMember("arguments", value: .object(try JSONObject(members: members))))
        }
        let result = try await perform("prompts/get", params: params, name: name, definition: .GetPromptResult)
        try checkLifetime()
        return try PromptResult(result)
    }

    /// `completion/complete` for an argument of a prompt or resource template.
    ///
    /// - Parameters:
    ///   - reference: The prompt or resource template being completed.
    ///   - name: The name of the argument to complete.
    ///   - value: The current argument value, including a partial value.
    ///   - previousArguments: Values of arguments already chosen (`context.arguments`).
    /// - Returns: Validated completion candidates and any reported pagination metadata.
    public func complete(_ reference: CompletionReference, argument name: String, value: String,
                         previousArguments: [String: String] = [:]) async throws -> Completion {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        var params = [JSONMember("ref", value: try reference.json),
                      JSONMember("argument", value: .object(try JSONObject(members: [JSONMember("name", value: .string(name)), JSONMember("value", value: .string(value))])))]
        if !previousArguments.isEmpty {
            let arguments = previousArguments.sorted { $0.key < $1.key }.map { JSONMember($0.key, value: .string($0.value)) }
            params.append(JSONMember("context", value: .object(try JSONObject(members: [JSONMember("arguments", value: .object(try JSONObject(members: arguments)))]))))
        }
        let result = try await perform("completion/complete", params: params, definition: .CompleteResult)
        try checkLifetime()
        return Completion(result)
    }

    /// Any request, for extension methods such as `tasks/get` or `skills/list`. The result is
    /// checked only as a JSON-RPC result object; the caller validates its shape.
    public func request(_ method: String, params: [JSONMember] = [], name: String? = nil) async throws -> JSON {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        let result = try await perform(method, params: params, name: name, definition: nil, acceptsExtensionResults: true)
        try checkLifetime()
        return result
    }

    // MARK: Subscriptions

    /// `subscriptions/listen`. `onEvent` first receives `.acknowledged` with the filters the
    /// server agreed to, then events, until the server ends the subscription (the call
    /// returns) or the calling task is cancelled.
    public func listen(_ filter: SubscriptionFilter, onEvent: @escaping @Sendable (ListenEvent) async throws -> Void) async throws {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        _ = try await perform("subscriptions/listen", params: [JSONMember("notifications", value: try filter.json)],
                              definition: .SubscriptionsListenResult, onEvent: onEvent)
        try checkLifetime()
    }

    // MARK: Request engine

    private func page<Item>(_ method: String, key: String, cursor: String?, definition: FrozenWireDefinition,
                            _ make: (JSON) throws -> Item) async throws -> Page<Item> {
        let params = cursor.map { [JSONMember("cursor", value: .string($0))] } ?? []
        let result = try await perform(method, params: params, definition: definition)
        try checkLifetime()
        let items = try (result.objectValue?[key]?.arrayValue ?? []).map(make)
        try checkLifetime()
        return Page(items: items, nextCursor: result.objectValue?["nextCursor"]?.stringValue, raw: result)
    }

    // Preserve monotonic, non-reused identities, including the last value.
    // Exhaustion is local refusal, not arithmetic overflow or silent reuse.
    private func identifier() throws -> Int {
        guard let id = nextID else { throw ClientError.invalidResponse("client request identifier exhausted") }
        nextID = id == Int.max ? nil : id + 1
        return id
    }

    /// Sends one request, answers input rounds, and returns the validated final result.
    private func perform(_ method: String, params: [JSONMember] = [], name: String? = nil, definition: FrozenWireDefinition?,
                         acceptsExtensionResults: Bool = false, parameterHeaders: [(name: String, value: String)] = [],
                         onProgress: (@Sendable (Progress) async -> Void)? = nil,
                         onLog: (@Sendable (LogMessage) async -> Void)? = nil,
                         onEvent: (@Sendable (ListenEvent) async throws -> Void)? = nil) async throws -> JSON {
        var continuation: [JSONMember] = []
        var round = 0, versionRetried = false
        while true {
            try checkLifetime()
            let id = try identifier()
            let token = onProgress == nil ? nil : "progress-\(id)"
            let body = try request(id: id, method: method, params: params + continuation, progressToken: token, logs: onLog != nil)
            let final = Mutex<JSON?>(nil)
            let subscription: SubscriptionAdmission?
            if onEvent != nil {
                guard let requested = params.first(where: { $0.key.string == "notifications" })?.value.objectValue else {
                    throw ClientError.invalidResponse("missing subscription filter")
                }
                subscription = SubscriptionAdmission(id: id, requested: requested)
            } else { subscription = nil }
            let validator = self.validator, limits = configuration.limits
            try checkLifetime()
            try await transport.exchange(OutgoingRequest(id: .integer(JSONNumber(integer: id)), method: method, name: name, body: body, parameterHeaders: parameterHeaders)) { frame in
                try self.checkLifetime()
                let message = try WireCodec.parse(Array(frame), limits: limits).result
                guard let object = message.objectValue else { throw ClientError.invalidResponse("message is not an object") }
                guard object["jsonrpc"]?.stringValue == "2.0" else { throw ClientError.invalidResponse("invalid JSON-RPC version") }
                if object["id"] != nil, object["method"] == nil {
                    guard Self.matches(object["id"], id) else { throw ClientError.invalidResponse("response for another request") }
                    // Presence includes explicit JSON null. A response has exactly one terminal member.
                    guard (object["result"] != nil) != (object["error"] != nil) else {
                        throw ClientError.invalidResponse("response must contain exactly one of result or error")
                    }
                    try self.checkLifetime()
                    try final.withLock { value in
                        guard value == nil else { throw ClientError.invalidResponse("second response") }
                        value = message
                    }
                    return
                }
                guard let notification = object["method"]?.stringValue, object["id"] == nil else { throw ClientError.invalidResponse("unexpected message") }
                guard object["result"] == nil, object["error"] == nil else {
                    throw ClientError.invalidResponse("notification contains response members")
                }
                if let params = object["params"], params.objectValue == nil {
                    throw ClientError.invalidResponse("notification params must be an object")
                }
                // input_required is also terminal for this exchange, not for the logical call.
                if final.withLock({ $0 != nil }) {
                    throw ClientError.invalidResponse(subscription != nil ? "notification after subscription response" : "notification after response")
                }
                try await Self.dispatch(notification, params: object["params"], raw: message, token: token, validator: validator,
                                        onProgress: onProgress, onLog: onLog, onEvent: onEvent, subscription: subscription,
                                        checkLifetime: { try self.checkLifetime() })
                try self.checkLifetime()
            }
            try checkLifetime()
            guard let response = final.withLock({ $0 })?.objectValue else { throw ClientError.noResponse }
            if let error = response["error"] {
                let failure = try Self.serverError(error)
                // UnsupportedProtocolVersionError: retry once when the server says it supports
                // our only version after all; otherwise report what it supports.
                if case .server(ClientError.Code.unsupportedProtocolVersion, _, let data) = failure {
                    let supported = data?.objectValue?["supported"]?.arrayValue?.compactMap(\.stringValue) ?? []
                    if supported.contains(Self.protocolVersion), !versionRetried { versionRetried = true; continue }
                    throw ClientError.unsupportedProtocol(supported: supported)
                }
                throw failure
            }
            guard var result = response["result"], let original = result.objectValue else { throw ClientError.invalidResponse("response without result") }
            // A result without resultType is complete (servers of earlier revisions omit it).
            if original["resultType"] == nil {
                result = .object(try JSONObject(members: Array(original) + [JSONMember("resultType", value: .string("complete"))]))
            }
            let object = result.objectValue!
            guard let resultType = object["resultType"]?.stringValue else {
                throw ClientError.invalidResponse("resultType must be a string")
            }
            switch resultType {
            case "input_required":
                // Only tools/call, resources/read and prompts/get support MRTR among
                // frozen Core client methods. Leave extension-owned methods unchanged.
                switch method {
                case "server/discover", "tools/list", "resources/list", "resources/templates/list",
                     "prompts/list", "completion/complete", "subscriptions/listen":
                    throw ClientError.invalidResponse("unexpected input_required for \(method)")
                default: break
                }
                guard try await validator.validate(result, as: .InputRequiredResult) else { throw ClientError.invalidResponse("InputRequiredResult") }
                try checkLifetime()
                round += 1
                guard round <= configuration.maximumInputRounds else { throw ClientError.tooManyInputRounds }
                continuation = []
                if let requests = object["inputRequests"]?.objectValue, !requests.isEmpty {
                    continuation.append(JSONMember("inputResponses", value: try await answer(requests)))
                }
                try checkLifetime()
                if let state = object["requestState"] { continuation.append(JSONMember("requestState", value: state)) }
            case "complete":
                if let definition { guard try await validator.validate(result, as: definition) else { throw ClientError.invalidResponse("\(method) result") } }
                try checkLifetime()
                try subscription?.complete(object)
                return result
            default:
                guard acceptsExtensionResults, try await validator.validate(result, as: .Result) else {
                    throw ClientError.invalidResponse("unexpected resultType for \(method)")
                }
                try checkLifetime()
                return result
            }
        }
    }

    private func request(id: Int, method: String, params: [JSONMember], progressToken: String?, logs: Bool) throws -> Data {
        var meta = [JSONMember("io.modelcontextprotocol/protocolVersion", value: .string(Self.protocolVersion)),
                    JSONMember("io.modelcontextprotocol/clientCapabilities", value: try configuration.capabilities())]
        if let info = configuration.info { meta.append(JSONMember("io.modelcontextprotocol/clientInfo", value: info)) }
        if logs, let level = configuration.logLevel { meta.append(JSONMember("io.modelcontextprotocol/logLevel", value: .string(level.rawValue))) }
        if let progressToken { meta.append(JSONMember("progressToken", value: .string(progressToken))) }
        let parameters = [JSONMember("_meta", value: .object(try JSONObject(members: meta)))] + params
        let message = JSON.object(try JSONObject(members: [
            JSONMember("jsonrpc", value: .string("2.0")), JSONMember("id", value: .number(JSONNumber(integer: id))),
            JSONMember("method", value: .string(method)), JSONMember("params", value: .object(try JSONObject(members: parameters)))]))
        return try WireCodec.write(message, limits: configuration.limits).result
    }

    /// Answers MRTR input requests (`{key: {"method": …, "params": …}}`) with the configured
    /// handlers and returns the validated responses by key, for extensions that carry input
    /// requests outside `tools/call`, such as `tasks/update`.
    public func answerInputRequests(_ requests: JSONObject) async throws -> JSON {
        let reservation = try admitExchange()
        defer { exchangeAdmission.release(reservation) }
        let result = try await answer(requests, validateRequests: true)
        try checkLifetime()
        return result
    }

    /// Whether a sampling content value is a top-level tool block or block array.
    /// Deliberately does not recurse into metadata or arbitrary nested JSON.
    private static func containsSamplingToolContent(_ content: JSON) -> Bool {
        let blocks = content.arrayValue ?? [content]
        return blocks.contains { block in
            guard let type = block.objectValue?["type"]?.stringValue else { return false }
            return type == "tool_use" || type == "tool_result"
        }
    }

    private enum PreparedInput: Sendable {
        case elicitation(ElicitationRequest, ClientConfiguration.Elicitation)
        case sampling(SamplingRequest, @Sendable (SamplingRequest) async throws -> SamplingResponse)
        case roots(@Sendable () async throws -> [Root])
        case raw(JSON, InputHandler)
    }

    /// Admit the whole batch before executing any input handler. Host effects cannot
    /// be rolled back if an already admitted handler or its result later fails.
    private func answer(_ requests: JSONObject, validateRequests: Bool = false) async throws -> JSON {
        try checkLifetime()
        var prepared: [(key: String, method: String, input: PreparedInput)] = []
        for entry in requests {
            try checkLifetime()
            guard let object = entry.value.objectValue, let method = object["method"]?.stringValue else {
                throw ClientError.invalidResponse("input request must be an object with a string method")
            }
            if let params = object["params"], params.objectValue == nil {
                throw ClientError.invalidResponse("input request params must be an object")
            }
            let none = JSON.object(try JSONObject())
            let params = object["params"] ?? none
            // The MRTR envelope already validates its entire InputRequests map.
            // Direct input maps bypass that envelope; validate known request shapes
            // before preparing their handlers, without closing the raw extension path.
            if validateRequests {
                let requestDefinition: FrozenWireDefinition?
                switch method {
                case "elicitation/create": requestDefinition = .ElicitRequest
                case "sampling/createMessage": requestDefinition = .CreateMessageRequest
                case "roots/list": requestDefinition = .ListRootsRequest
                default: requestDefinition = nil
                }
                if let requestDefinition {
                    guard try await validator.validate(entry.value, as: requestDefinition) else {
                        throw ClientError.invalidResponse("input request for \(method)")
                    }
                }
            }
            let input: PreparedInput
            switch method {
            case "elicitation/create":
                guard let elicitation = configuration.elicitation else { throw ClientError.unsupportedInput(method: method) }
                let request = try ElicitationRequest(params)
                switch request.mode {
                case .form: guard elicitation.form else { throw ClientError.unsupportedInput(method: method) }
                case .url: guard elicitation.url else { throw ClientError.unsupportedInput(method: method) }
                }
                input = .elicitation(request, elicitation)
            case "sampling/createMessage":
                guard let sampling = configuration.sampling else { throw ClientError.unsupportedInput(method: method) }
                // ClientConfiguration advertises sampling without the tools capability.
                guard params.objectValue?["tools"] == nil, params.objectValue?["toolChoice"] == nil else {
                    throw ClientError.unsupportedInput(method: method)
                }
                let request = try SamplingRequest(params)
                guard !request.messages.contains(where: { Self.containsSamplingToolContent($0.content) }) else {
                    throw ClientError.unsupportedInput(method: method)
                }
                input = .sampling(request, sampling)
            case "roots/list":
                guard let roots = configuration.roots else { throw ClientError.unsupportedInput(method: method) }
                input = .roots(roots)
            default:
                // The public host dictionary is String-keyed, but a peer
                // method is an exact protocol identity, not canonical equivalence.
                let handlers = configuration.additionalInputHandlers
                guard let index = handlers.index(forKey: method),
                      handlers[index].key.utf8.elementsEqual(method.utf8) else {
                    throw ClientError.unsupportedInput(method: method)
                }
                input = .raw(params, handlers[index].value)
            }
            prepared.append((entry.key.string, method, input))
        }

        var responses: [JSONMember] = []
        for entry in prepared {
            try checkLifetime()
            let response: JSON, definition: FrozenWireDefinition
            switch entry.input {
            case .elicitation(let request, let elicitation):
                let reply = try await elicitation.handler(request)
                try checkLifetime()
                if case .accept(let content) = reply {
                    switch request.mode {
                    case .form(let schema):
                        guard let content else { throw ClientError.invalidResponse("accepted form without content") }
                        guard try await validator.conforms(.object(content), to: schema) else {
                            throw ClientError.invalidResponse("elicitation content does not match requestedSchema")
                        }
                    case .url:
                        guard content == nil else { throw ClientError.invalidResponse("accepted URL with form content") }
                    }
                }
                response = try reply.json; definition = .ElicitResult
            case .sampling(let request, let sampling):
                let sampled = try await sampling(request)
                try checkLifetime()
                // Basic Sampling does not advertise sampling.tools, so tool blocks
                // cannot be returned as if this client executed a tool loop.
                guard !Self.containsSamplingToolContent(sampled.content) else {
                    throw ClientError.invalidResponse("sampling result contains tool content without sampling.tools capability")
                }
                response = try sampled.json; definition = .CreateMessageResult
            case .roots(let roots):
                response = try await roots().json; definition = .ListRootsResult
            case .raw(let params, let handler):
                response = try await handler(params); definition = .Result
            }
            try checkLifetime()
            guard try await validator.validate(response, as: definition) else { throw ClientError.invalidResponse("handler result for \(entry.method)") }
            try checkLifetime()
            responses.append(JSONMember(entry.key, value: response))
        }
        try checkLifetime()
        return .object(try JSONObject(members: responses))
    }

    private static func dispatch(_ method: String, params: JSON?, raw: JSON, token: String?, validator: WireValidator,
                                 onProgress: (@Sendable (Progress) async -> Void)?, onLog: (@Sendable (LogMessage) async -> Void)?,
                                 onEvent: (@Sendable (ListenEvent) async throws -> Void)?, subscription: SubscriptionAdmission?,
                                 checkLifetime: @Sendable () throws -> Void) async throws {
        try checkLifetime()
        let object = params?.objectValue
        func check(_ definition: FrozenWireDefinition) async throws {
            guard try await validator.validate(raw, as: definition) else { throw ClientError.invalidResponse(method) }
            try checkLifetime()
        }
        switch method {
        case "notifications/progress":
            try await check(.ProgressNotification)
            guard let onProgress, let token, object?["progressToken"]?.stringValue == token else { return }
            await onProgress(Progress(progress: (try? object?["progress"]?.numberValue?.doubleValue(policy: .rounded)) ?? 0,
                                      total: try? object?["total"]?.numberValue?.doubleValue(policy: .rounded),
                                      message: object?["message"]?.stringValue))
        case "notifications/message":
            try await check(.LoggingMessageNotification)
            await onLog?(LogMessage(level: object?["level"]?.stringValue.flatMap(LoggingLevel.init(rawValue:)) ?? .info, logger: object?["logger"]?.stringValue,
                                    data: object?["data"] ?? .null))
        case "notifications/subscriptions/acknowledged":
            try await check(.SubscriptionsAcknowledgedNotification)
            try subscription?.acknowledge(object)
            try await onEvent?(.acknowledged(object?["notifications"] ?? .null))
        case "notifications/tools/list_changed":
            try await check(.ToolListChangedNotification)
            try subscription?.admit(method, params: object)
            try await onEvent?(.toolsChanged)
        case "notifications/resources/list_changed":
            try await check(.ResourceListChangedNotification)
            try subscription?.admit(method, params: object)
            try await onEvent?(.resourcesChanged)
        case "notifications/prompts/list_changed":
            try await check(.PromptListChangedNotification)
            try subscription?.admit(method, params: object)
            try await onEvent?(.promptsChanged)
        case "notifications/resources/updated":
            try await check(.ResourceUpdatedNotification)
            try subscription?.admit(method, params: object)
            try await onEvent?(.resourceUpdated(uri: object?["uri"]?.stringValue ?? ""))
        case "notifications/cancelled":
            try await check(.CancelledNotification)
        default:
            // Extension notifications (for example notifications/tasks) on a listen stream.
            if let onEvent {
                try subscription?.admit(method, params: object)
                try await onEvent(.notification(method: method, params: params ?? .null))
            }
        }
    }

    private static func matches(_ value: JSON?, _ id: Int) -> Bool {
        guard let number = value?.numberValue else { return false }
        return (try? number.integer(as: Int.self)) == id
    }

    private static func serverError(_ error: JSON) throws -> ClientError {
        guard let object = error.objectValue,
              let number = object["code"]?.numberValue,
              let code = try? number.integer(as: Int.self),
              let message = object["message"]?.stringValue else {
            throw ClientError.invalidResponse("invalid error object")
        }
        return .server(code: code, message: message, data: object["data"])
    }
}

/// Validates frozen definitions with shared immutable plans. Only server-supplied
/// schema plans remain in this validator's client-local cache.
actor WireValidator {
    private let frozenPlans: ClientFrozenWirePlanCache
    static let compileLimits = ClientFrozenWirePlanCache.compileLimits

    // Match the existing frozen-cache logical-byte ceiling. Count separately
    // bounds dictionary entries; the weight is not a heap/RSS measurement.
    private let maximumDynamicSchemas: Int
    private let maximumDynamicRetainedBytes: UInt64
    private var dynamicRetainedBytes: UInt64 = 0

    init(frozenPlans: ClientFrozenWirePlanCache = .shared,
         maximumDynamicSchemas: Int = 256,
         maximumDynamicRetainedBytes: UInt64 = 33_554_432) {
        precondition((1...256).contains(maximumDynamicSchemas))
        precondition((1...33_554_432).contains(maximumDynamicRetainedBytes))
        self.frozenPlans = frozenPlans
        self.maximumDynamicSchemas = maximumDynamicSchemas
        self.maximumDynamicRetainedBytes = maximumDynamicRetainedBytes
    }

    /// Client-local immutable plans for server-supplied schemas. The raw overload
    /// of the compiler charges schema admission and compilation in one meter.
    private var schemas: [JSON: CompiledJSONSchema] = [:]

    struct DynamicSchemaSnapshot: Sendable {
        let count: Int
        let retainedBytes: UInt64
    }

    // Internal observation only: no new public configuration or API.
    var dynamicSchemaSnapshot: DynamicSchemaSnapshot {
        .init(count: schemas.count, retainedBytes: dynamicRetainedBytes)
    }

    func retainsDynamicSchema(_ schema: JSON) -> Bool { schemas[schema] != nil }

    /// Validates `value` against a server-supplied JSON Schema with Swift-JSON's validator.
    /// A schema that does not compile offline (for example a remote `$ref`) is an error,
    /// never a skipped check. Cache exhaustion changes retention, not validation.
    func conforms(_ value: JSON, to schema: JSON) throws -> Bool {
        try Task.checkCancellation()
        let plan: CompiledJSONSchema
        if let cached = schemas[schema] { plan = cached }
        else {
            let report: JSONOperationReport<CompiledJSONSchema>
            do { report = try SchemaCompilerAdapter.compile(schema, limits: Self.compileLimits) }
            catch is CancellationError { throw CancellationError() }
            catch { throw ClientError.invalidResponse("schema cannot be compiled offline: \(error)") }
            try Task.checkCancellation()
            plan = report.result
            // The raw compile report includes the admitted schema key and
            // compiled plan in its peak logical retained bytes, including
            // preparation scratch. A full cache does not evict warm plans;
            // this immutable miss is evaluated without retaining it.
            let weight = report.statistics.peakLogicalRetainedBytes
            if schemas.count < maximumDynamicSchemas,
               weight <= maximumDynamicRetainedBytes - dynamicRetainedBytes {
                schemas[schema] = plan
                dynamicRetainedBytes += weight
            }
        }
        let valid = try SchemaValidatorAdapter.validate(value, against: plan, limits: Self.compileLimits).result.isValid
        try Task.checkCancellation()
        return valid
    }

    func validate(_ value: JSON, as definition: FrozenWireDefinition) async throws -> Bool {
        try Task.checkCancellation()
        let compiled = try await frozenPlans.plan(for: definition)
        try Task.checkCancellation()
        // Do not hold the shared cache actor during instance-specific evaluation.
        let valid = try compiled.validate(value, limits: Self.compileLimits).result
        try Task.checkCancellation()
        return valid
    }
}
