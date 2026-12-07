import Foundation
import MCPProtocol
import MCPServer
import MCPTasks

@main struct Probe {
    static func main() async throws {
        let a = "\u{e9}"
        let b = "e\u{301}"
        let p = VerifiedPrincipal(subject: ScalarText(a), issuer: ScalarText("issuer"), resource: ScalarText("resource"), scopes: [])
        let q = VerifiedPrincipal(subject: ScalarText(b), issuer: ScalarText("issuer"), resource: ScalarText("resource"), scopes: [])
        let owner = TaskOwner(p)
        let other = TaskOwner(q)
        let store = InMemoryTaskStore()
        let now = Date(timeIntervalSince1970: 1_000)
        let record = TaskRecord(id: "document-review-probe", owner: owner, created: now, expires: now.addingTimeInterval(60), updated: now)
        try await store.create(record)
        let loaded = await store.load(id: record.id, owner: other, now: now)
        print("utf8_equal=\(a.utf8.elementsEqual(b.utf8))")
        print("principals_equal=\(p == q)")
        print("task_owners_equal=\(owner == other)")
        print("different_scalar_owner_loads_record=\(loaded != nil)")
    }
}
