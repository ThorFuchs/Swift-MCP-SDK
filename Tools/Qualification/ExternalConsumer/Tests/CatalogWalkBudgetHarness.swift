struct Checks {
    var count = 0
    mutating func check(_ yes: Bool, _ label: String) {
        count += 1
        precondition(yes, label)
    }
    mutating func expect(_ expected: CatalogWalkBudget.Failure, _ label: String, _ body: () throws -> Void) {
        do { try body(); preconditionFailure(label) }
        catch let failure as CatalogWalkBudget.Failure { check(failure == expected, label) }
        catch { preconditionFailure("unexpected \(error): \(label)") }
    }
}
@main struct Harness {
    static func main() async throws {
        var c = Checks()
        func make(_ pages: Int = 3, _ items: Int = 3, _ bytes: Int = 20, _ work: UInt64 = 30) -> CatalogWalkBudget {
            .init(maximumPages: pages, maximumItems: items, maximumBytes: bytes, maximumWork: work, perPageWork: 10)
        }
        var b = make()
        c.expect(.invalidState, "unreserved") { try b.acceptPage(itemCount: 0, serializedBytes: 0, nextCursor: nil) }
        try b.beginPage(); c.check(b.pages == 1 && b.work == 10 && b.pending, "reserve")
        c.expect(.invalidState, "already pending") { try b.beginPage() }
        try b.acceptPage(itemCount: 1, serializedBytes: 4, nextCursor: "")
        c.check(!b.complete && !b.pending && b.items == 1 && b.bytes == 4, "empty cursor not terminal")
        try b.beginPage(); let before = b
        c.expect(.repeatedCursor, "empty repeats") { try b.acceptPage(itemCount: 0, serializedBytes: 1, nextCursor: "") }
        c.check(b == before, "repeat atomic")
        try b.acceptPage(itemCount: 1, serializedBytes: 4, nextCursor: "é")
        try b.beginPage()
        try b.acceptPage(itemCount: 1, serializedBytes: 10, nextCursor: nil)
        c.check(b.complete && b.items == 3 && b.bytes == 20 && b.pages == 3 && b.work == 30, "inclusive bounds")
        c.expect(.invalidState, "completed walk") { try b.beginPage() }
        var exact = make(3, 0, 20)
        try exact.beginPage(); try exact.acceptPage(itemCount: 0, serializedBytes: 1, nextCursor: "é")
        try exact.beginPage(); try exact.acceptPage(itemCount: 0, serializedBytes: 1, nextCursor: "e\u{301}")
        c.check(exact.bytes == 7 && !exact.complete, "distinct unicode cursors")
        try exact.beginPage(); let state = exact
        c.expect(.repeatedCursor, "exact repeat") { try exact.acceptPage(itemCount: 0, serializedBytes: 1, nextCursor: "é") }
        c.check(exact == state, "exact repeat atomic")
        var page = make(1); try page.beginPage(); try page.acceptPage(itemCount: 0, serializedBytes: 0, nextCursor: "x")
        c.expect(.limit, "page exhaustion") { try page.beginPage() }
        c.check(!page.complete && page.pages == 1, "not partial success")
        var work = make(3, 3, 20, 10); try work.beginPage(); try work.acceptPage(itemCount: 0, serializedBytes: 1, nextCursor: "x")
        c.expect(.limit, "work exhaustion") { try work.beginPage() }
        c.check(work.work == 10 && !work.complete, "no extra reservation")
        var limits = make(); try limits.beginPage(); let snapshot = limits
        for (items, bytes, cursor) in [(Int.max, 0, nil), (-1, 0, nil), (0, Int.max, nil), (0, -1, nil), (0, 20, "x")] as [(Int, Int, String?)] {
            c.expect(.limit, "bad counts") { try limits.acceptPage(itemCount: items, serializedBytes: bytes, nextCursor: cursor) }
            c.check(limits == snapshot, "bad count atomic")
        }
        let cancelled = Task { () -> Bool in
            withUnsafeCurrentTask { $0?.cancel() }
            var local = make()
            do { try local.beginPage(); return false }
            catch is CancellationError { return local.pages == 0 && local.work == 0 && !local.pending }
            catch { return false }
        }
        c.check(await cancelled.value, "precancelled")
        print("P04_CATALOG_CHECKS=\(c.count) PASS")
    }
}
