// SPDX-License-Identifier: Apache-2.0
import JSON

/// The server-side envelope projection for a recognized request or cancellation notification.
public enum IncomingEnvelope: Sendable {
    case request(Request), cancellation(JSONObject)
    /// The request fields retained by envelope projection, before method-specific schema validation.
    public struct Request: Sendable {
        /// The original JSON envelope retained for subsequent processing.
        public let raw: JSON
        /// The request ID validated by the RequestID JSON initializer.
        public let id: RequestID
        /// The method name retained with scalar-exact identity.
        public let method: ScalarText
        /// The request parameters object.
        public let params: JSONObject
        /// The client-supplied protocol version accepted by envelope projection.
        public let version: ScalarText
        /// The client-capabilities object supplied in the request metadata.
        public let capabilities: JSONObject
    }
}
/// A wire-model or validation failure reported by MCPProtocol operations.
public enum WireFailure: Error, Sendable, Equatable {
    case invalidLimit, limit, invalidRequest, invalidParams, unsupportedVersion, forbiddenDirection
}

/// Bounded projection of the envelope only. Method-specific schemas are selected
/// by dispatch from the same frozen generation; this is not all-definition validation.
public enum EnvelopeProjection {
    /// Tests whether a JSON value has the fields of a JSON-RPC notification.
    ///
    /// This recognition predicate returns false for a present ID, including null,
    /// or for other nonmatching values. It does not validate notification payloads
    /// or throw; the caller owns subsequent handling and lookup-work accounting.
    ///
    /// - Parameter raw: The already parsed JSON value to inspect.
    /// - Returns: Whether its envelope fields match the notification predicate.
    public static func isNotification(_ raw: JSON) -> Bool {
        guard let object = raw.objectValue else { return false }
        return object["jsonrpc"]?.stringValue?.utf8.elementsEqual("2.0".utf8) == true
            && object["method"]?.stringValue != nil && object["id"] == nil
            && object["result"] == nil && object["error"] == nil
    }
    /// An envelope projection together with the lookup work it consumed.
    public struct Report: Sendable {
        /// The projected request or cancellation notification.
        public let result: IncomingEnvelope
        /// The lookup work charged while projecting the envelope.
        public let workUnits: UInt64
    }
    /// Projects a request or cancellation envelope using a bounded lookup account.
    ///
    /// Requests require an ID and protocol-version and capability metadata.
    /// Cancellation notifications instead require a valid `params.requestId` and
    /// accept an optional string reason. Known non-client-request methods are
    /// rejected, while unknown names may pass for later dispatch; method names
    /// are limited to 1,024 UTF-8 bytes. This operation does not validate a
    /// method-specific schema. Task cancellation is checked during member lookup.
    ///
    /// - Parameters:
    ///   - raw: The already parsed JSON value.
    ///   - workUnits: Positive lookup-work allowance for this operation.
    /// - Returns: The projected envelope and the work consumed.
    /// - Throws: A `WireFailure` for an invalid limit, exhausted work, unsupported direction, version or envelope; cancellation may also propagate.
    public static func decode(_ raw: JSON, workUnits: UInt64 = 65_536) throws -> Report {
        var account = try ProjectionWork(workUnits)
        guard let object = raw.objectValue,
              try account.member("jsonrpc", in: object)?.stringValue == "2.0",
              let method = try account.member("method", in: object)?.stringValue,
              try account.member("result", in: object) == nil,
              try account.member("error", in: object) == nil else { throw WireFailure.invalidRequest }
        guard method.utf8.count <= 1024 else { throw WireFailure.limit }
        let params = try account.member("params", in: object)?.objectValue
        let idValue = try account.member("id", in: object)
        if idValue == nil {
            guard method.utf8.elementsEqual(WireMethod.cancelled.rawValue.utf8), let params,
                  let target = try account.member("requestId", in: params) else { throw WireFailure.forbiddenDirection }
            _ = try RequestID(target)
            if let reason = try account.member("reason", in: params), reason.stringValue == nil { throw WireFailure.invalidParams }
            return .init(result: .cancellation(params), workUnits: account.consumed)
        }
        let id = try RequestID(idValue!)
        if let known = WireMethod(rawValue: method), known.leg != .clientRequest { throw WireFailure.forbiddenDirection }
        guard let params, let meta = try account.member("_meta", in: params)?.objectValue,
              let version = try account.member(ProtocolMetadata.protocolVersion, in: meta)?.stringValue,
              let caps = try account.member(ProtocolMetadata.clientCapabilities, in: meta)?.objectValue else {
            throw WireFailure.invalidParams
        }
        guard version.utf8.elementsEqual(ProtocolMetadata.version.utf8) else { throw WireFailure.unsupportedVersion }
        return .init(result: .request(.init(raw: raw, id: id, method: ScalarText(method), params: params,
            version: ScalarText(version), capabilities: caps)), workUnits: account.consumed)
    }
}

/// Server-owned lookup charges examined bytes, including nonmatching unknown keys.
private struct ProjectionWork {
    private var remaining: UInt64
    private let total: UInt64
    var consumed: UInt64 { total - remaining }
    init(_ total: UInt64) throws {
        guard total > 0 else { throw WireFailure.invalidLimit }; self.total = total; remaining = total
    }
    mutating func member(_ name: String, in object: JSONObject) throws -> JSON? {
        for member in object {
            try Task.checkCancellation()
            let cost = UInt64(member.key.string.utf8.count) + UInt64(name.utf8.count) + 1
            guard cost <= remaining else { throw WireFailure.limit }; remaining -= cost
            if member.key.string.utf8.elementsEqual(name.utf8) { return member.value }
        }
        return nil
    }
}
