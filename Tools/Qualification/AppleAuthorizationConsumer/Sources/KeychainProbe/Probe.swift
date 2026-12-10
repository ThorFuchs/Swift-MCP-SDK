// SPDX-License-Identifier: Apache-2.0
import Foundation
import AppleAuthorizationProbe
import MCPClientAuthorization
#if os(macOS)
import Darwin

/// Explicit, synthetic two-process witness. No OAuth traffic, real accounts
/// or broad Keychain deletion. The host must authorize and sign it first.
@main struct KeychainProbe {
    private enum Failure: Error { case usage, assertion }
    private static let a = URL(string: "https://example.invalid/mcp/a")!
    private static let b = URL(string: "https://example.invalid/mcp/b")!
    private static func authorization(_ label: String, resource: URL, migrated: Bool = false) -> StoredAuthorization {
        .init(issuer: migrated ? "https://issuer2.invalid" : "https://issuer.invalid",
              resource: resource.absoluteString, clientID: "synthetic-client",
              clientSecret: nil, authentication: .none, accessToken: "synthetic-" + label,
              refreshToken: "synthetic-refresh-" + label, scopes: ["read"], expiresAt: nil)
    }

    static func main() async {
        do { try await run() }
        catch {
            // Never print errors or authorization objects containing secrets.
            print("IC06_KEYCHAIN_PROBE_HOLD")
            Darwin.exit(1)
        }
    }

    private static func run() async throws {
        let args = CommandLine.arguments
        guard args.count == 4, args[3] == "--allow-synthetic-keychain-write",
              let id = UUID(uuidString: args[2]) else { throw Failure.usage }
        let namespace = id.uuidString.lowercased()
        let store = try KeychainTokenStoreProbe(namespace: namespace)
        let shadow = try KeychainTokenStoreProbe(namespace: namespace + ".shadow")
        let first = authorization("a", resource: a), second = authorization("b", resource: b)
        let isolated = authorization("shadow", resource: a)
        switch args[1] {
        case "write":
            guard try await store.load(endpoint: a) == nil,
                  try await store.load(endpoint: b) == nil,
                  try await shadow.load(endpoint: a) == nil else { throw Failure.assertion }
            try await store.save(first, endpoint: a)
            try await store.save(second, endpoint: b)
            try await shadow.save(isolated, endpoint: a)
            print("IC06_KEYCHAIN_SYNTHETIC_WRITE_COMPLETE")
        case "reopen":
            guard try await store.load(endpoint: a) == first,
                  try await store.load(endpoint: b) == second,
                  try await shadow.load(endpoint: a) == isolated else { throw Failure.assertion }
            let migrated = authorization("a-migrated", resource: URL(string: "https://example.invalid/mcp")!, migrated: true)
            try await store.save(migrated, endpoint: a)
            guard try await store.load(endpoint: a) == migrated,
                  try await store.load(endpoint: b) == second,
                  try await shadow.load(endpoint: a) == isolated else { throw Failure.assertion }
            // Deletion must work even when the caller has been cancelled.
            let deletion = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                try await store.delete(endpoint: a)
            }
            try await deletion.value
            guard try await store.load(endpoint: a) == nil,
                  try await store.load(endpoint: b) == second,
                  try await shadow.load(endpoint: a) == isolated else { throw Failure.assertion }
            try await store.delete(endpoint: b)
            try await shadow.delete(endpoint: a)
            guard try await store.load(endpoint: b) == nil,
                  try await shadow.load(endpoint: a) == nil else { throw Failure.assertion }
            print("IC06_KEYCHAIN_SYNTHETIC_REOPEN_REPLACE_ISOLATE_DELETE_COMPLETE")
        case "cleanup":
            try await store.delete(endpoint: a)
            try await store.delete(endpoint: b)
            try await shadow.delete(endpoint: a)
            print("IC06_KEYCHAIN_SYNTHETIC_CLEANUP_COMPLETE")
        default: throw Failure.usage
        }
    }
}
#else
@main struct KeychainProbe {
    static func main() { fatalError("Use an explicitly signed host application on iOS") }
}
#endif
