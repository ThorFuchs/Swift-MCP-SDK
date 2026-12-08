// SPDX-License-Identifier: Apache-2.0
import JSON

/// Protocol, response-validation and input-handling failures reported by the client.
///
/// Transport and other underlying errors can propagate separately. A remote
/// JSON-RPC error is represented by ``server(code:message:data:)`` except where
/// the client translates a recognized protocol-version error to
/// ``unsupportedProtocol(supported:)``.
public enum ClientError: Error, Sendable, Equatable {
    /// A JSON-RPC error response. `-32021` carries `data.requiredCapabilities`.
    case server(code: Int, message: String, data: JSON?)
    /// A response or notification that is not valid for 2026-07-28.
    case invalidResponse(String)
    /// The server does not support protocol revision 2026-07-28.
    case unsupportedProtocol(supported: [String])
    /// The server asked for input (`method`) that no configured handler answers.
    case unsupportedInput(method: String)
    /// More input rounds than `ClientConfiguration.maximumInputRounds`.
    case tooManyInputRounds
    /// The exchange ended without a response.
    case noResponse
}

extension ClientError {
    /// JSON-RPC and MCP 2026-07-28 error codes, for matching `.server(code:...)`.
    public enum Code {
        public static let parseError = -32700
        public static let invalidRequest = -32600
        public static let methodNotFound = -32601
        public static let invalidParams = -32602
        public static let internalError = -32603
        /// `MissingRequiredClientCapabilityError`; `data.requiredCapabilities` names what is missing.
        public static let missingRequiredCapabilities = -32021
        /// `UnsupportedProtocolVersionError`; the client reports it as `.unsupportedProtocol`.
        public static let unsupportedProtocolVersion = -32022
    }

    /// The numeric code of a stored JSON-RPC server error, or nil for another case.
    ///
    /// The client may translate an unsupported-version server response into
    /// ``unsupportedProtocol(supported:)``, which does not expose a server code.
    public var serverCode: Int? { if case .server(let code, _, _) = self { return code }; return nil }

    /// Extension names in a missing-capability server error's data.
    ///
    /// Returns an empty array for another error, absent or non-object data, or
    /// a missing or non-object `requiredCapabilities.extensions` member. The
    /// values associated with extension names are not interpreted here; no
    /// ordering guarantee is made.
    public var requiredExtensions: [String] {
        guard case .server(Code.missingRequiredCapabilities, _, let data?) = self,
              let extensions = data.objectValue?["requiredCapabilities"]?.objectValue?["extensions"]?.objectValue else { return [] }
        return extensions.map { $0.key.string }
    }
}
