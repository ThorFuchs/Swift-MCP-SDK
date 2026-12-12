import Upstream
func head(_ sender: consuming Sender) async throws -> some Writer {
    async let watchdog: Void = Task.sleep(for: .zero)
    let writer = try await sender.head()
    try await watchdog
    return writer
}
func body<W: Writer>(_ writer: consuming W) async throws {
    var writer = writer
    try await writer.write()
    try await writer.finish()
}
func exchange(_ sender: consuming Sender) async throws {
    let writer = try await head(sender)
    #if RED
    async let output: Void = body(writer)
    try await output
    #else
    try await body(writer)
    #endif
}
@main struct Main {
    static func main() async throws {
        let storage = Storage()
        try await exchange(Sender(storage:storage))
        let observed = await storage.snapshot()
        precondition(observed == [1,1])
        print("WRITER_OWNERSHIP_GREEN writes=1 finishes=1")
    }
}
