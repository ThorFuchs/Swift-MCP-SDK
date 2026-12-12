// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Internal record format of the opt-in host probe, not MCP wire JSON.
/// No tokens, endpoint, or decoder descriptions are ever part of its errors.
enum RecordFailure: Error, Equatable { case invalidNamespace, invalidEndpoint, invalidRecord, tooLarge }

struct AuthorizationRecord: Codable, Equatable, Sendable {
    var version = 1
    let endpoint: String
    let issuer: String
    let resource: String
    let clientID: String
    let clientSecret: String?
    let authentication: String
    let accessToken: String
    let refreshToken: String?
    let scopes: [String]
    let expiresAt: Date?

    static let maximumBytes = 262_144

    static func validateNamespace(_ namespace: String) throws {
        guard (1...128).contains(namespace.utf8.count), namespace.utf8.allSatisfy({
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || [45,46,95].contains($0)
        }) else { throw RecordFailure.invalidNamespace }
    }

    static func endpointKey(_ endpoint: URL) throws -> String {
        let text = endpoint.absoluteString
        guard (1...4096).contains(text.utf8.count),
              let c = URLComponents(url: endpoint, resolvingAgainstBaseURL: false),
              c.scheme == "https", c.host?.isEmpty == false,
              c.user == nil, c.password == nil, c.fragment == nil else { throw RecordFailure.invalidEndpoint }
        return text
    }

    func validate(endpoint expected: String) throws {
        guard version == 1, endpoint.utf8.elementsEqual(expected.utf8),
              !issuer.isEmpty, !resource.isEmpty, !clientID.isEmpty, !accessToken.isEmpty,
              ["none", "client_secret_basic", "client_secret_post"].contains(authentication),
              expiresAt?.timeIntervalSinceReferenceDate.isFinite != false else { throw RecordFailure.invalidRecord }
        guard scopes.count <= 256, scopes.allSatisfy({ $0.utf8.count <= 4096 }) else { throw RecordFailure.tooLarge }
        var remaining = Self.maximumBytes / 2
        for field in [endpoint,issuer,resource,clientID,clientSecret ?? "",authentication,accessToken,refreshToken ?? ""] + scopes {
            guard field.utf8.count <= remaining else { throw RecordFailure.tooLarge }
            remaining -= field.utf8.count
        }
    }

    func encode(endpoint expected: String) throws -> Data {
        try validate(endpoint: expected)
        let encoder = PropertyListEncoder(); encoder.outputFormat = .binary
        let data: Data
        do { data = try encoder.encode(self) } catch { throw RecordFailure.invalidRecord }
        guard data.count <= Self.maximumBytes else { throw RecordFailure.tooLarge }
        return data
    }

    static func decode(_ data: Data, endpoint expected: String) throws -> Self {
        guard data.count <= maximumBytes else { throw RecordFailure.tooLarge }
        let record: Self
        do { record = try PropertyListDecoder().decode(Self.self, from: data) }
        catch { throw RecordFailure.invalidRecord }
        try record.validate(endpoint: expected)
        return record
    }
}
