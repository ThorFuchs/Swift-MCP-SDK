// SPDX-License-Identifier: Apache-2.0
import JSON

/// The integer codes supported by the SDK's standard and modern protocol-error helpers.
public enum ProtocolErrorCode: Int64, Sendable {
    case parse = -32700, invalidRequest = -32600, methodNotFound = -32601
    case invalidParams = -32602, internalError = -32603, headerMismatch = -32020
    case missingCapability = -32021, unsupportedVersion = -32022
}
/// Builds bounded JSON-RPC error envelopes and reports encoder work.
public enum ErrorEnvelope {
    /// Encodes a standard error and reports the JSON encoder's work.
    ///
    /// An absent request ID is encoded as null rather than a fabricated ID.
    ///
    /// The capability and version-specific codes require their associated data
    /// and are rejected by this overload.
    ///
    /// - Parameters:
    ///   - code: A supported standard error code.
    ///   - id: The request ID, or nil to encode JSON null.
    ///   - limits: Limits passed to the JSON encoder.
    /// - Returns: The JSON envelope and encoder statistics.
    /// - Throws: `WireFailure.invalidParams` for the data-bearing capability or
    ///   version codes, or an error propagated by the encoder.
    public static func make(code: ProtocolErrorCode, id: RequestID?, limits: JSONLimits) throws -> JSONOperationReport<JSON> {
        let message: String
        switch code {
        case .parse: message = "Parse error"
        case .invalidRequest: message = "Invalid Request"
        case .methodNotFound: message = "Method not found"
        case .invalidParams: message = "Invalid params"
        case .internalError: message = "Internal error"
        case .headerMismatch: message = "HeaderMismatch"
        case .missingCapability, .unsupportedVersion: throw WireFailure.invalidParams
        }
        return try JSONValueEncoder(options: .init(limits: limits)).encodeWithReport(
            Envelope(id: id?.value ?? .null, error: Payload(code: code.rawValue, message: message)))
    }
    private struct Envelope: Encodable {
        let jsonrpc = "2.0"
        let id: JSON
        let error: Payload
    }
    private struct Payload: Encodable { let code: Int64; let message: String }
}

/// A standard error or a modern error carrying the data needed by its envelope.
public enum ModernProtocolError: Sendable {
    case standard(ProtocolErrorCode)
    case resourceNotFound(uri: ScalarText)
    case unsupportedVersion(requested: ScalarText)
    case missingCapability(required: MCPWire.ClientCapabilities)
}
extension ErrorEnvelope {
    /// Encodes a modern error envelope, using JSON null when the ID is absent.
    ///
    /// The resource URI is limited to 4,096 UTF-8 bytes and the requested
    /// version to 256 bytes. Encoder limits also apply. A standard wrapper around
    /// a capability or version-specific code is rejected by the generic overload.
    ///
    /// - Parameters:
    ///   - error: The error and associated data to encode.
    ///   - id: The request ID, or nil when the request cannot be identified.
    ///   - limits: Limits passed to the JSON encoder.
    /// - Returns: The encoded JSON envelope and encoder statistics.
    /// - Throws: `WireFailure.limit` for an oversized URI or version, or an error from standard-error construction or JSON encoding.
    public static func make(_ error: ModernProtocolError, id: RequestID?, limits: JSONLimits) throws -> JSONOperationReport<JSON> {
        struct Version: Encodable { let requested: String; let supported = [ProtocolMetadata.version] }
        struct Required: Encodable { let requiredCapabilities: JSON }
        struct Resource: Encodable { let uri: String }
        struct Payload<Data: Encodable>: Encodable { let code: Int64; let message: String; let data: Data }
        struct Envelope<Data: Encodable>: Encodable { let jsonrpc = "2.0"; let id: JSON; let error: Payload<Data> }
        let encoder = JSONValueEncoder(options: .init(limits: limits))
        switch error {
        case .standard(let code): return try make(code: code, id: id, limits: limits)
        case .resourceNotFound(let uri):
            guard uri.description.utf8.count <= 4096 else { throw WireFailure.limit }
            return try encoder.encodeWithReport(Envelope(id: id?.value ?? .null,
                error: Payload(code: -32602, message: "Resource not found", data: Resource(uri: uri.description))))
        case .unsupportedVersion(let requested):
            guard requested.description.utf8.count <= 256 else { throw WireFailure.limit }
            return try encoder.encodeWithReport(Envelope(id: id?.value ?? .null,
                error: Payload(code: -32022, message: "UnsupportedProtocolVersion",
                               data: Version(requested: requested.description))))
        case .missingCapability(let required):
            return try encoder.encodeWithReport(Envelope(id: id?.value ?? .null,
                error: Payload(code: -32021, message: "MissingRequiredClientCapability",
                               data: Required(requiredCapabilities: required.value))))
        }
    }
}
