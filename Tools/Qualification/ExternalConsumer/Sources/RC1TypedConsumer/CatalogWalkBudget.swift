// SPDX-License-Identifier: Apache-2.0

/// Host-local finite listing policy for the independent consumer, not an SDK
/// API, shared cache, measured work/RSS limit, or snapshot guarantee.
/// Every fetch pre-reserves a page and a configured wire-operation allowance.
/// Account for observed items (including filtered ones), serialized page bytes
/// and exact cursor bytes. Never return a successful partial catalog.
struct CatalogWalkBudget: Equatable, Sendable {
    enum Failure: Error, Equatable { case invalidState, limit, repeatedCursor }
    let maximumPages: Int
    let maximumItems: Int
    let maximumBytes: Int
    let maximumWork: UInt64
    let perPageWork: UInt64

    private(set) var pages = 0
    private(set) var items = 0
    private(set) var bytes = 0
    private(set) var work: UInt64 = 0
    private(set) var pending = false
    private(set) var complete = false
    private var seen = Set<[UInt8]>()

    init(maximumPages: Int, maximumItems: Int, maximumBytes: Int, maximumWork: UInt64, perPageWork: UInt64) {
        precondition(maximumPages > 0 && maximumItems >= 0 && maximumBytes > 0 && perPageWork > 0)
        self.maximumPages = maximumPages; self.maximumItems = maximumItems; self.maximumBytes = maximumBytes
        self.maximumWork = maximumWork; self.perPageWork = perPageWork
    }

    mutating func beginPage() throws {
        try Task.checkCancellation()
        guard !pending, !complete else { throw Failure.invalidState }
        guard pages < maximumPages, perPageWork <= maximumWork - work else { throw Failure.limit }
        pages += 1
        work += perPageWork
        pending = true
    }

    mutating func acceptPage(itemCount: Int, serializedBytes: Int, nextCursor: String?) throws {
        try Task.checkCancellation()
        guard pending, !complete else { throw Failure.invalidState }
        guard itemCount >= 0, itemCount <= maximumItems - items,
              serializedBytes >= 0, serializedBytes <= maximumBytes - bytes else { throw Failure.limit }
        let cursorBytes = nextCursor?.utf8.count ?? 0
        guard cursorBytes <= maximumBytes - bytes - serializedBytes else { throw Failure.limit }
        let exactCursor = nextCursor.map { Array($0.utf8) }
        if let exactCursor {
            guard !seen.contains(exactCursor) else { throw Failure.repeatedCursor }
            seen.insert(exactCursor)
        }
        items += itemCount
        bytes += serializedBytes + cursorBytes
        pending = false
        complete = nextCursor == nil
    }
}
