// SPDX-License-Identifier: Apache-2.0
/// Header-only bearer credential syntax shared by local IPC and OAuth policies.
/// This is parsing, not authentication. Never log the returned credential.
public enum HTTPBearerCredentials {
    public enum Failure: Error, Sendable, Equatable { case missingToken, invalidRequest }

    /// Requires one syntactically valid Bearer credential, with the same 8192-byte
    /// bound and token grammar as the OAuth middleware. Unsupported schemes are
    /// missing credentials; duplicates and malformed Bearer syntax are invalid.
    public static func token(in headers: HeaderFields) throws -> String {
        let raw: String?
        do { raw = try headers.uniqueValue("Authorization") }
        catch { throw Failure.invalidRequest }
        guard let raw else { throw Failure.missingToken }
        // Reject before copying/parsing credentials. HeaderFields independently
        // bounds the whole header population. This boundary accepts header-only
        // bearer credentials; it never chooses among duplicate carriers.
        guard raw.utf8.count <= 8192 else { throw Failure.invalidRequest }
        let bytes = Array(raw.utf8)
        guard let space = bytes.firstIndex(of: 32) else {
            if raw.lowercased() == "bearer" { throw Failure.invalidRequest }
            guard HeaderFields.validName(raw) else { throw Failure.invalidRequest }
            throw Failure.missingToken
        }
        let scheme = String(decoding: bytes[..<space], as: UTF8.self)
        guard HeaderFields.validName(scheme) else { throw Failure.invalidRequest }
        // RFC6750 section3.1: an unsupported scheme receives the normal Bearer
        // challenge without an error attribute, rather than invalid_token.
        guard scheme.lowercased() == "bearer" else { throw Failure.missingToken }
        let token = bytes.dropFirst(space).drop(while: { $0 == 32 })
        guard !token.isEmpty else { throw Failure.invalidRequest }
        var padding = false
        for byte in token {
            if byte == 61 { padding = true; continue }
            guard !padding, (48...57).contains(byte) || (65...90).contains(byte) ||
                  (97...122).contains(byte) || [45, 46, 95, 126, 43, 47].contains(byte) else {
                throw Failure.invalidRequest
            }
        }
        guard token.first != 61 else { throw Failure.invalidRequest }
        return String(decoding: token, as: UTF8.self)
    }
}
