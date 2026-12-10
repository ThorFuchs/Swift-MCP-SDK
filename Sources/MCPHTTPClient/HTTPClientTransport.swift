// SPDX-License-Identifier: Apache-2.0
import AsyncHTTPClient
import Foundation
import MCPClient
import NIOCore
import NIOHTTP1

public enum HTTPClientTransportError: Error, Sendable, Equatable {
    /// A non-success status without a JSON-RPC body.
    case status(Int)
    /// A response that is neither `application/json` nor `text/event-stream`.
    case contentType(String)
    /// A message or SSE event larger than `HTTPClientTransport.maximumMessageBytes`.
    case messageTooLarge
}

/// Streamable HTTP for MCP 2026-07-28: one POST per request with `MCP-Protocol-Version`,
/// `Mcp-Method`, `Mcp-Name` and mirrored `Mcp-Param-*` headers; the response is a single
/// JSON message or an SSE stream of notifications ending with the response. Closing the
/// stream (cancelling the calling task) is the cancellation signal.
/// One transport and its value copies share finite exchange/byte reservations.
/// Refused exchanges throw a local ClientError.invalidResponse before dispatch.
/// If a built-in authorizer retires an established context or is signed out,
/// discard this transport and its copies and construct a new transport and Client.
/// Bootstrap may answer challenges before the first non-challenge response.
/// Local retirement cannot undo requests or callbacks already admitted to external
/// owners. Hosts using custom headers or authorizers must keep the same effective
/// context for this lifetime, replacing the transport and Client on change.
public struct HTTPClientTransport: ClientTransport {
    public let endpoint: URL
    public let maximumMessageBytes: Int
    public let timeout: TimeAmount
    private let client: HTTPClient
    private let headers: @Sendable () async throws -> [(name: String, value: String)]
    private let authorization: (any HTTPClientAuthorizing)?
    private let admission: ClientIOAdmission
    private let lifetime: HTTPAuthorizationLifetime.Binding?

    /// - Parameters:
    ///   - client: the AsyncHTTPClient to use; the caller owns its lifetime (`.shared` by default).
    ///   - timeout: deadline of one exchange, including listen streams.
    ///   - authorization: supplies credentials and handles `401`/`403` challenges; a request
    ///     is retried at most once per status after the handler obtained new credentials,
    ///     provided the bound authority has not retired.
    ///   - headers: extra headers per request.
    public init(endpoint: URL, client: HTTPClient = .shared, maximumMessageBytes: Int = 16 * 1024 * 1024,
                timeout: TimeAmount = .hours(1), authorization: (any HTTPClientAuthorizing)? = nil,
                headers: @escaping @Sendable () async throws -> [(name: String, value: String)] = { [] }) {
        self.init(endpoint: endpoint, client: client, maximumMessageBytes: maximumMessageBytes,
                  timeout: timeout, authorization: authorization, admission: .httpDefault(), headers: headers)
    }

    // Internal policy injection. Copies of either initializer share the same owner.
    init(endpoint: URL, client: HTTPClient = .shared, maximumMessageBytes: Int = 16 * 1024 * 1024,
         timeout: TimeAmount = .hours(1), authorization: (any HTTPClientAuthorizing)? = nil,
         admission: ClientIOAdmission,
         headers: @escaping @Sendable () async throws -> [(name: String, value: String)] = { [] }) {
        self.endpoint = endpoint; self.client = client; self.maximumMessageBytes = maximumMessageBytes
        self.timeout = timeout; self.authorization = authorization; self.headers = headers
        self.admission = admission
        lifetime = (authorization as? any HTTPAuthorizationLifetimeReporting)?.authorizationLifetime.bind()
    }

    public var mirrorsToolParameters: Bool { true }

    private func checkActiveExchange() throws {
        try Task.checkCancellation()
        try checkClientLifetime()
    }

    public func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        try checkActiveExchange()
        try request.requireWireID()
        guard maximumMessageBytes > 0 else { throw HTTPClientTransportError.messageTooLarge }
        guard let reservation = ClientIOAdmission.Charge.http(body: UInt64(request.body.count),
                  responseLimit: maximumMessageBytes), admission.reserve(reservation) else {
            throw ClientError.invalidResponse("HTTP exchange admission limit exceeded")
        }
        defer { admission.release(reservation) }
        // One retry per authorization step: after a 401 and after a 403 (step-up).
        var retried: Set<Int> = []
        while true {
            try checkActiveExchange()
            var http = HTTPClientRequest(url: endpoint.absoluteString)
            http.method = .POST
            var headerBytes: UInt64 = 0
            // Each attempt owns its header charges until the attempt actually
            // unwinds. The outer body/response reservation spans retries.
            defer { admission.release(.init(exchanges: 0, bytes: headerBytes)) }
            func addHeader(_ name: String, _ value: String, replacing: Bool = false) throws {
                try checkActiveExchange()
                guard let charge = ClientIOAdmission.Charge.header(nameBytes: UInt64(name.utf8.count),
                          valueBytes: UInt64(value.utf8.count)), admission.reserve(charge) else {
                    throw ClientError.invalidResponse("HTTP exchange admission limit exceeded")
                }
                // The aggregate ledger already proved the addition fits.
                headerBytes += charge.bytes
                if replacing { http.headers.replaceOrAdd(name: name, value: value) }
                else { http.headers.add(name: name, value: value) }
            }
            try addHeader("Content-Type", "application/json")
            try addHeader("Accept", "application/json, text/event-stream")
            try addHeader("MCP-Protocol-Version", Client.protocolVersion)
            try addHeader("Mcp-Method", request.method)
            if let name = request.name { try addHeader("Mcp-Name", HeaderValue.encode(name)) }
            for header in request.parameterHeaders { try addHeader(header.name, header.value) }
            let extraHeaders = try await headers()
            try checkActiveExchange()
            for header in extraHeaders { try addHeader(header.name, header.value) }
            var sentAuthorization: String?
            let attempt: HTTPAuthorizationLifetime.Attempt?
            if let authorization {
                let authorizedHeaders: [(name: String, value: String)]
                if let stamped = authorization as? any HTTPAuthorizationStamped, let lifetime {
                    let bound = try await stamped.boundAuthorizationHeaders(for: endpoint, binding: lifetime)
                    authorizedHeaders = bound.headers
                    attempt = bound.attempt
                } else {
                    authorizedHeaders = try await authorization.authorizationHeaders(for: endpoint)
                    // Only package reporting fixtures use this fallback. The
                    // built-in OAuth owner stamps headers atomically.
                    attempt = try lifetime?.attempt()
                }
                try checkActiveExchange()
                try attempt?.check()
                for header in authorizedHeaders {
                    try addHeader(header.name, header.value, replacing: true)
                    if header.name.lowercased() == "authorization" { sentAuthorization = header.value }
                }
            } else {
                attempt = nil
            }
            try checkActiveExchange()
            try attempt?.check()
            http.body = .bytes(ByteBuffer(bytes: request.body))

            try checkActiveExchange()
            try attempt?.check()
            let response = try await client.execute(http, timeout: timeout)
            try checkActiveExchange()
            try attempt?.check()
            let status = Int(response.status.code)
            if let authorization, status == 401 || status == 403 {
                // The body is buffered, so the request can be sent again unchanged.
                _ = try? await response.body.collect(upTo: 64 * 1024)
                try checkActiveExchange()
                try attempt?.check()
                let challenge = HTTPAuthorizationChallenge(endpoint: endpoint, status: status,
                    wwwAuthenticate: response.headers["WWW-Authenticate"], sentAuthorization: sentAuthorization)
                if !retried.contains(status) {
                    let retry: Bool
                    if let stamped = authorization as? any HTTPAuthorizationStamped, let attempt {
                        retry = try await stamped.boundHandleChallenge(challenge, attempt: attempt)
                    } else {
                        retry = try await authorization.handleChallenge(challenge)
                    }
                    // A bootstrap credential change may advance the attempt
                    // epoch, but a sealed authority cannot advance its binding.
                    try checkActiveExchange()
                    if retry { retried.insert(status); continue }
                }
                try checkActiveExchange()
                throw HTTPClientTransportError.status(status)
            }
            // Establish the lifetime atomically before handing any non-challenge
            // response to Core (including an anonymous or SSE response).
            try attempt?.admitResponse()
            try await deliver(response, receive: receive)
            try checkActiveExchange()
            try attempt?.check()
            return
        }
    }

    private func deliver(_ response: HTTPClientResponse, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        try checkActiveExchange()
        let guardedReceive: @Sendable (Data) async throws -> Void = { data in
            try self.checkActiveExchange()
            try await receive(data)
            try self.checkActiveExchange()
        }
        let types = response.headers["Content-Type"]
        let type = types.first?.lowercased() ?? ""
        let representation = HTTPResponseMediaType.classify(types)
        if representation == .eventStream {
            var parser = ServerSentEvents(maximumBytes: maximumMessageBytes)
            for try await chunk in response.body {
                try checkActiveExchange()
                // Consume directly from the received chunk. Await each event
                // before parsing the next; never accumulate a batch of events.
                try await parser.deliver(chunk.readableBytesView, receive: guardedReceive)
            }
            try checkActiveExchange()
            if let event = try parser.finishEvent() {
                try await guardedReceive(event)
                try checkActiveExchange()
            }
            return
        }
        if representation == .json {
            // JSON-RPC errors arrive with 4xx statuses (for example HeaderMismatch); deliver them.
            let body = try await response.body.collect(upTo: maximumMessageBytes)
            try checkActiveExchange()
            try await guardedReceive(Data(body.readableBytesView))
            try checkActiveExchange()
            return
        }
        guard (200..<300).contains(Int(response.status.code)) else { throw HTTPClientTransportError.status(Int(response.status.code)) }
        throw HTTPClientTransportError.contentType(type)
    }
}

extension HTTPClientTransport: ClientLifetimeChecking {
    package func checkClientLifetime() throws { try lifetime?.check() }
}
