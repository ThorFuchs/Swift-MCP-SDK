public protocol Writer {
    mutating func write() async throws
    consuming func finish() async throws
}
public actor Storage {
    private var writes = 0
    private var finishes = 0
    public init() {}
    func recordWrite() { writes += 1 }
    func recordFinish() { finishes += 1 }
    public func snapshot() -> [Int] { [writes, finishes] }
}
struct Concrete: Sendable, Writer {
    let storage: Storage
    func write() async throws { await storage.recordWrite() }
    consuming func finish() async throws { await storage.recordFinish() }
}
public struct Sender: ~Copyable {
    let storage: Storage
    public init(storage: Storage) { self.storage = storage }
    public consuming func head() async throws -> some Writer { Concrete(storage:storage) }
}
