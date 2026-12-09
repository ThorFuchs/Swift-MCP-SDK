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
public struct HTTPClientTransport: ClientTransport {
    public let endpoint: URL
    public let maximumMessageBytes: Int
    public let timeout: TimeAmount
    private let client: HTTPClient
    private let headers: @Sendable () async throws -> [(name: String, value: String)]
    private let authorization: (any HTTPClientAuthorizing)?
    private let admission: ClientIOAdmission

    /// - Parameters:
    ///   - client: the AsyncHTTPClient to use; the caller owns its lifetime (`.shared` by default).
    ///   - timeout: deadline of one exchange, including listen streams.
    ///   - authorization: supplies credentials and handles `401`/`403` challenges; a request
    ///     is retried at most once per status after the handler obtained new credentials.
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
    }

    public var mirrorsToolParameters: Bool { true }

    public func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        try Task.checkCancellation()
        guard maximumMessageBytes > 0 else { throw HTTPClientTransportError.messageTooLarge }
        guard let reservation = ClientIOAdmission.Charge.http(body: UInt64(request.body.count),
                  responseLimit: maximumMessageBytes), admission.reserve(reservation) else {
            throw ClientError.invalidResponse("HTTP exchange admission limit exceeded")
        }
        defer { admission.release(reservation) }
        // One retry per authorization step: after a 401 and after a 403 (step-up).
        var retried: Set<Int> = []
        while true {
            try Task.checkCancellation()
            var http = HTTPClientRequest(url: endpoint.absoluteString)
            http.method = .POST
            var headerBytes: UInt64 = 0
            // Each attempt owns its header charges until the attempt actually
            // unwinds. The outer body/response reservation spans retries.
            defer { admission.release(.init(exchanges: 0, bytes: headerBytes)) }
            func addHeader(_ name: String, _ value: String, replacing: Bool = false) throws {
                try Task.checkCancellation()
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
            try Task.checkCancellation()
            for header in extraHeaders { try addHeader(header.name, header.value) }
            var sentAuthorization: String?
            if let authorization {
                let authorizedHeaders = try await authorization.authorizationHeaders(for: endpoint)
                try Task.checkCancellation()
                for header in authorizedHeaders {
                    try addHeader(header.name, header.value, replacing: true)
                    if header.name.lowercased() == "authorization" { sentAuthorization = header.value }
                }
            }
            try Task.checkCancellation()
            http.body = .bytes(ByteBuffer(bytes: request.body))

            let response = try await client.execute(http, timeout: timeout)
            try Task.checkCancellation()
            let status = Int(response.status.code)
            if let authorization, status == 401 || status == 403 {
                // The body is buffered, so the request can be sent again unchanged.
                _ = try? await response.body.collect(upTo: 64 * 1024)
                try Task.checkCancellation()
                let challenge = HTTPAuthorizationChallenge(endpoint: endpoint, status: status,
                    wwwAuthenticate: response.headers["WWW-Authenticate"], sentAuthorization: sentAuthorization)
                if !retried.contains(status), try await authorization.handleChallenge(challenge) {
                    try Task.checkCancellation()
                    retried.insert(status); continue
                }
                try Task.checkCancellation()
                throw HTTPClientTransportError.status(status)
            }
            try await deliver(response, receive: receive)
            return
        }
    }

    private func deliver(_ response: HTTPClientResponse, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        let type = response.headers.first(name: "Content-Type")?.lowercased() ?? ""
        if type.hasPrefix("text/event-stream") {
            var parser = ServerSentEvents(maximumBytes: maximumMessageBytes)
            for try await chunk in response.body {
                // Consume directly from the received chunk. Await each event
                // before parsing the next; never accumulate a batch of events.
                try await parser.deliver(chunk.readableBytesView, receive: receive)
            }
            try Task.checkCancellation()
            if let event = try parser.finishEvent() {
                try await receive(event)
                try Task.checkCancellation()
            }
            return
        }
        if type.hasPrefix("application/json") {
            // JSON-RPC errors arrive with 4xx statuses (for example HeaderMismatch); deliver them.
            let body = try await response.body.collect(upTo: maximumMessageBytes)
            try Task.checkCancellation()
            try await receive(Data(body.readableBytesView))
            try Task.checkCancellation()
            return
        }
        guard (200..<300).contains(Int(response.status.code)) else { throw HTTPClientTransportError.status(Int(response.status.code)) }
        throw HTTPClientTransportError.contentType(type)
    }
}
