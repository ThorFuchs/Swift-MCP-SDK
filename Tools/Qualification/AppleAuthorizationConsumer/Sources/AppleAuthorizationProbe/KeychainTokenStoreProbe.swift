// SPDX-License-Identifier: Apache-2.0
import CryptoKit
import Foundation
import LocalAuthentication
import MCPClientAuthorization
import Security

/// Host-owned, foreground-only qualification store. No access-group or
/// entitlement changes, no synchronization, no fallback to another keychain.
/// A separate store or process must obey TokenStore's one-owner-per-key rule.
public actor KeychainTokenStoreProbe: TokenStore {
    private enum Failure: Error { case status(OSStatus), invalidRecord }
    private let service: String

    public init(namespace: String) throws {
        try AuthorizationRecord.validateNamespace(namespace)
        service = "org.swift-mcp-sdk.ic06." + namespace
    }

    private func query(endpoint: String) -> [String: Any] {
        let account = SHA256.hash(data: Data(endpoint.utf8)).map { String(format: "%02x", $0) }.joined()
        let context = LAContext()
        context.interactionNotAllowed = true
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false,
            kSecUseDataProtectionKeychain as String: true,
            kSecUseAuthenticationContext as String: context
        ]
    }

    private func read(endpoint: String) throws -> AuthorizationRecord? {
        var request = query(endpoint: endpoint)
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        request[kSecReturnData as String] = true
        var object: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &object)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure.status(status) }
        guard let data = object as? Data else { throw Failure.invalidRecord }
        return try AuthorizationRecord.decode(data, endpoint: endpoint)
    }

    public func load(endpoint: URL) async throws -> StoredAuthorization? {
        try Task.checkCancellation()
        let key = try AuthorizationRecord.endpointKey(endpoint)
        guard let record = try read(endpoint: key) else { try Task.checkCancellation(); return nil }
        guard let method = TokenEndpointAuthentication(rawValue: record.authentication) else {
            throw Failure.invalidRecord
        }
        try Task.checkCancellation()
        return .init(issuer: record.issuer, resource: record.resource,
            clientID: record.clientID, clientSecret: record.clientSecret, authentication: method,
            accessToken: record.accessToken, refreshToken: record.refreshToken,
            scopes: record.scopes, expiresAt: record.expiresAt)
    }

    public func save(_ authorization: StoredAuthorization, endpoint: URL) async throws {
        try Task.checkCancellation()
        let key = try AuthorizationRecord.endpointKey(endpoint)
        let record = AuthorizationRecord(endpoint: key, issuer: authorization.issuer,
            resource: authorization.resource, clientID: authorization.clientID,
            clientSecret: authorization.clientSecret, authentication: authorization.authentication.rawValue,
            accessToken: authorization.accessToken, refreshToken: authorization.refreshToken,
            scopes: authorization.scopes, expiresAt: authorization.expiresAt)
        let data = try record.encode(endpoint: key)
        // Verify the exact endpoint record before replacing an existing entry.
        // No suspension between read and mutation in this owner. Cross-process
        // coordination remains host-owned; a racing duplicate add fails closed.
        let prior = try read(endpoint: key)
        try Task.checkCancellation()
        var attributes = query(endpoint: key)
        let status: OSStatus
        if prior != nil {
            let update: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            ]
            status = SecItemUpdate(attributes as CFDictionary, update as CFDictionary)
        } else {
            attributes[kSecValueData as String] = data
            attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(attributes as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure.status(status) }
        // An admitted mutation completes even if its caller becomes cancelled.
        // The SDK's signOut waits for it before issuing the final delete.
    }

    public func delete(endpoint: URL) async throws {
        // Deliberately do not reject cancellation: signOut must still delete
        // after an admitted mutation has completed.
        let key = try AuthorizationRecord.endpointKey(endpoint)
        guard try read(endpoint: key) != nil else { return }
        let status = SecItemDelete(query(endpoint: key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure.status(status) }
    }
}
