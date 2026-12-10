// SPDX-License-Identifier: Apache-2.0

/// Finite per-operation retention envelope, measured in logical bytes, not RSS.
/// A batch either replaces all admitted weights or leaves the owner unchanged.
/// Repeated identities replace their charge; no eviction loses replay history.
struct TaskRetentionLedger<Key: Hashable & Sendable>: Sendable {
    let maximumEntries: Int
    let maximumBytes: UInt64
    private var weights: [Key: UInt64] = [:]
    private(set) var retainedBytes: UInt64 = 0

    init(maximumEntries: Int, maximumBytes: UInt64) {
        precondition(maximumEntries >= 0)
        self.maximumEntries = maximumEntries
        self.maximumBytes = maximumBytes
    }

    var count: Int { weights.count }
    func contains(_ key: Key) -> Bool { weights[key] != nil }

    /// Check all replacements before committing any. The capacity uses
    /// inclusive count and byte limits, including exact boundary values.
    mutating func admit(_ updates: [(key: Key, bytes: UInt64)]) -> Bool {
        var staged: [Key: UInt64] = [:]
        var count = weights.count
        var total = retainedBytes
        for (key, bytes) in updates {
            let previous = staged[key] ?? weights[key]
            if previous == nil {
                guard count < maximumEntries else { return false }
                count += 1
            }
            let base = total - (previous ?? 0)
            guard bytes <= maximumBytes - base else { return false }
            total = base + bytes
            staged[key] = bytes
        }
        for (key, bytes) in staged { weights[key] = bytes }
        retainedBytes = total
        return true
    }

    /// Charge the exact UTF-8 identity and a fixed logical entry overhead.
    static func identityBytes(_ count: Int) -> UInt64 {
        precondition(count >= 0)
        return UInt64(count) + 32
    }
}
