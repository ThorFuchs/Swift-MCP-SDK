// SPDX-License-Identifier: Apache-2.0
import JSON

/// Protocol, validation and input-handling failures. Transport and upstream JSON
/// errors propagate separately; host callback errors are not converted to server errors.
/// CancellationError can also indicate a locally retired authorization lifetime.
/// None of these local failures establishes whether a dispatched operation executed.
public enum ClientError: Error, Sendable, Equatable {
    /// A JSON-RPC error response with an exact mathematical integer code
    /// representable as Int. Opaque data is preserved; `-32021` carries
    /// `data.requiredCapabilities`.
    case server(code: Int, message: String, data: JSON?)
    /// Wire validation failure or local admission/representation refusal.
    /// A local capacity, identity or origin failure is not a claim that the
    /// peer violated MCP. The reason is diagnostic text, not a wire error code.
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

    /// The server's error code, for `.server` errors.
    public var serverCode: Int? { if case .server(let code, _, _) = self { return code }; return nil }

    /// The extensions a `-32021` error names in `data.requiredCapabilities.extensions`.
    public var requiredExtensions: [String] {
        guard case .server(Code.missingRequiredCapabilities, _, let data?) = self,
              let extensions = data.objectValue?["requiredCapabilities"]?.objectValue?["extensions"]?.objectValue else { return [] }
        return extensions.map { $0.key.string }
    }
}
