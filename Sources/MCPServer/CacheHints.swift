// SPDX-License-Identifier: Apache-2.0
import JSON

/// Cache policy hints attached to supported server results.
///
/// The values describe intended client caching; creating hints does not create
/// a cache or enforce isolation between authorization contexts. The default is
/// a private result with a zero-millisecond time-to-live.
public struct CacheHints: Sendable {
    /// The intended cache-sharing scope.
    ///
    /// `private` restricts reuse to the same authorization context; `public`
    /// indicates the result is intended for sharing across contexts. A host
    /// must select a scope appropriate for the actual result and audience.
    public enum Scope: String, Sendable { case `private`, `public` }
    /// The nonnegative time-to-live hint, in milliseconds.
    public let ttlMilliseconds: Int64
    /// The intended cache-sharing scope.
    public let scope: Scope
    /// Creates cache hints with a bounded time-to-live.
    ///
    /// - Parameters:
    ///   - ttlMilliseconds: The hint in milliseconds, from 0 through 3,600,000.
    ///   - scope: The intended cache-sharing scope.
    /// - Throws: `CoreFailure.invalidPolicy` if the time-to-live is outside the allowed range.
    public init(ttlMilliseconds: Int64 = 0, scope: Scope = .private) throws {
        guard ttlMilliseconds >= 0, ttlMilliseconds <= 3_600_000 else { throw CoreFailure.invalidPolicy }
        self.ttlMilliseconds = ttlMilliseconds; self.scope = scope
    }
    func apply(to result: JSON, budget: RequestBudget) async throws -> JSON {
        struct Hints: Encodable { let ttlMs: Int64; let cacheScope: String }
        let values = try await budget.performJSON { try JSONValueEncoder(options: .init(limits: $0)).encodeWithReport(Hints(ttlMs: ttlMilliseconds, cacheScope: scope.rawValue)) }
        return try await RuntimeJSON.overlay(result, members: values.objectValue!.members, budget: budget)
    }
}
