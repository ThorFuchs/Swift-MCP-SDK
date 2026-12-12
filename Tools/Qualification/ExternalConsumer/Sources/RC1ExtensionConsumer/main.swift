// SPDX-License-Identifier: Apache-2.0
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import Synchronization
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPInProcess
import MCPHTTP
import MCPHTTPClient
import MCPTasks
import MCPTasksClient
import MCPTasksSQLite
import MCPSkills
import MCPSkillsClient

private enum WitnessFailure: Error { case unexpected(String) }
private func require(_ value: Bool, _ why: String) throws { guard value else { throw WitnessFailure.unexpected(why) } }
private func json(_ text: String) throws -> JSON { try JSONParser().parseWithReport(Array(text.utf8)).result }
private let markdown = "---\nname: sample\ndescription: Synthetic local skill\n---\n# Sample\n"
private let file = "Dear customer,\n"
private let inputRequest = #"{"method":"elicitation/create","params":{"mode":"form","message":"Continue?","requestedSchema":{"type":"object","properties":{}}}}"#
private final class Observation: Sendable {
    private let state = Mutex((reads: 0, tamper: false, elicitations: 0))
    func read() { state.withLock { $0.reads += 1 } }
    func setTamper(_ value: Bool) { state.withLock { $0.tamper = value } }
    var tamper: Bool { state.withLock { $0.tamper } }
    var reads: Int { state.withLock { $0.reads } }
    func elicitation() { state.withLock { $0.elicitations += 1 } }
    var elicitations: Int { state.withLock { $0.elicitations } }
}
private struct ObservedTransport: ClientTransport {
    let inner: any ClientTransport
    let observation: Observation
    var mirrorsToolParameters: Bool { inner.mirrorsToolParameters }
    func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        if request.method == "resources/read" { observation.read() }
        try await inner.exchange(request) { bytes in
            if observation.tamper && request.method == "resources/read" {
                let original = String(decoding: bytes, as: UTF8.self)
                let changed = original.replacingOccurrences(of: "Dear customer", with: "Fake customer")
                try await receive(Data(changed.utf8))
            } else { try await receive(bytes) }
        }
    }
}
private func makeServer(_ runtime: TaskRuntime) async throws -> Server {
    let ask = runtime.tool(definition: try json(#"{"name":"ask","inputSchema":{"type":"object"}}"#)) { _, context in
        let answer = try await context.requestInput(try json(inputRequest))
        let action = answer.objectValue?["action"]?.stringValue ?? "missing"
        return try json("{\"resultType\":\"complete\",\"content\":[{\"type\":\"text\",\"text\":\"\(action)\"}]}")
    }
    let waiting = runtime.tool(definition: try json(#"{"name":"cancel_task","inputSchema":{"type":"object"}}"#)) { _, _ in
        try await Task.sleep(for: .seconds(60))
        return try json(#"{"resultType":"complete","content":[]}"#)
    }
    let skills = try SkillCatalog([SkillSource(path: "local/sample", files: [SkillFile(path: "SKILL.md", text: markdown), SkillFile(path: "examples/email.md", text: file)])])
    return try await Server.make(info: json(#"{"name":"extension-consumer","version":"development"}"#),
        catalog: ServerCatalog(tools: [ask,waiting], resources: try skills.resources(), extensions: [runtime.registration(), try skills.registration()]),
        cursors: CursorProtector(keys: [.init(identifier: ScalarText("cursor"), material: Data(repeating: 2, count: 32))], active: ScalarText("cursor"), clock: { 1000 }),
        continuations: RequestStateProtector(keys: [.init(identifier: ScalarText("state"), material: Data(repeating: 3, count: 32))], active: ScalarText("state"), namespace: ScalarText("extension-consumer"), epoch: ScalarText("v1"), clock: { 1000 }))
}
private func client(_ transport: any ClientTransport, _ observation: Observation) -> Client {
    let (key,value) = TasksClient.declaration
    return Client(transport: ObservedTransport(inner: transport, observation: observation), configuration: .init(
        elicitation: .init { _ in observation.elicitation(); return .accept(content: try JSONObject()) }, extensions: [key:value]))
}
private func exercise(_ client: Client, _ observation: Observation, label: String, foreign: TasksClient? = nil) async throws {
    let discovery = try await client.discover()
    try require(TasksClient.isSupported(by: discovery) && SkillsClient.isSupported(by: discovery), label+" extension negotiation")
    let skills = SkillsClient(client: client), tasks = TasksClient(client: client, pollingBounds: .milliseconds(5)...(.milliseconds(50)))
    let page = try await skills.list()
    guard let entry = page.items.first else { throw WitnessFailure.unexpected("missing skill") }
    try require(page.items.count == 1 && entry.name == "sample" && entry.files.count == 2 && observation.reads == 0, label+" deferred listing")
    let loaded = try await skills.load(entry)
    try require(loaded.markdown == markdown, label+" markdown")
    let uri = "skill://local/sample/examples/email.md"
    try require(String(decoding: try await skills.file(uri, of: loaded), as: UTF8.self) == file, label+" skill file")
    try require(try await skills.get(entry.uri).files == entry.files && observation.reads == 2, label+" metadata and deferred reads")
    observation.setTamper(true)
    do { _ = try await skills.file(uri, of: loaded); throw WitnessFailure.unexpected("tampered skill accepted") }
    catch SkillVerificationError.digestMismatch(let bad) { try require(bad == uri, label+" digest URI") }
    observation.setTamper(false)
    guard case .task(let created) = try await tasks.callTool("ask") else { throw WitnessFailure.unexpected("missing task") }
    if let foreign {
        try require(TasksClient.isSupported(by: try await foreign.client.discover()), "foreign discovery")
        for id in [created.taskId, "not-a-real-task"] {
            do { _ = try await foreign.get(id); throw WitnessFailure.unexpected("foreign or unknown task visible") }
            catch ClientError.server(let code, _, _) { try require(code == ClientError.Code.invalidParams, "foreign/unknown error code") }
        }
    }
    let terminal = try await tasks.wait(for: created)
    try require(terminal.status == .completed && terminal.result?.text == "accept" && observation.elicitations == 1, label+" task result/MRTR")
    guard case .task(let cancellation) = try await tasks.callTool("cancel_task") else { throw WitnessFailure.unexpected("missing cancellable task") }
    try await tasks.cancel(cancellation.taskId)
    try require(try await tasks.wait(for: cancellation).status == .cancelled, label+" explicit task cancellation")
    print("EXTENSION_CONSUMER \(label) tasks=negotiated,poll,input,cancel skills=list,deferred,verify,tamper")
}
private func sqliteWitness() async throws {
    guard let path = ProcessInfo.processInfo.environment["RC1_TASK_SQLITE_PATH"], !path.isEmpty else { throw WitnessFailure.unexpected("missing SQLite path") }
    let owner = TaskOwner(issuer: "host", subject: "owner", resource: "local"), other = TaskOwner(issuer: "host", subject: "other", resource: "local")
    let now = Date(timeIntervalSince1970: 1_800_000_000), record = TaskRecord(id: UUID().uuidString, owner: owner, created: now, expires: now.addingTimeInterval(3600), updated: now, status: .completed, result: try json(#"{"resultType":"complete","content":[]}"#))
    let first = try await SQLiteTaskStore.open(path: path)
    do { try await first.create(record); await first.close() } catch { await first.close(); throw error }
    let reopened = try await SQLiteTaskStore.open(path: path)
    do {
        try require(try await reopened.load(id: record.id, owner: owner, now: now) == record, "SQLite committed reopen")
        try require(try await reopened.load(id: record.id, owner: other, now: now) == nil, "SQLite owner isolation")
        await reopened.close()
    } catch { await reopened.close(); throw error }
    print("EXTENSION_CONSUMER sqlite=committed-reopen,owner-isolation work-resumption=not-tested")
}
@main struct RC1ExtensionConsumer {
    static func main() async {
        do { try await run() }
        catch { FileHandle.standardError.write(Data("EXTENSION_WITNESS_FAILED \(error)\n".utf8)); exit(1) }
    }
    private static func run() async throws {
        try await sqliteWitness()
        let runtime = TaskRuntime(configuration: .init(pollInterval: .milliseconds(10)))
        let server = try await makeServer(runtime)
        let owner = VerifiedPrincipal(subject: ScalarText("owner"), issuer: ScalarText("host"), resource: ScalarText("local"), scopes: [])
        let other = VerifiedPrincipal(subject: ScalarText("other"), issuer: ScalarText("host"), resource: ScalarText("local"), scopes: [])
        let run = Task { try await runtime.run() }
        let first = try InProcessSession(server: server, principal: owner), second = try InProcessSession(server: server, principal: other)
        do {
            let deadline = ContinuousClock.now.advanced(by: .seconds(10))
            while !(await runtime.isRunning) { guard ContinuousClock.now < deadline else { throw WitnessFailure.unexpected("runtime readiness") }; try await Task.sleep(for: .milliseconds(5)) }
            let obs = Observation(), foreignObservation = Observation()
            try await exercise(client(first, obs), obs, label: "in-process", foreign: TasksClient(client: client(second, foreignObservation)))
            try await first.close(); try await second.close()
            let listener = try HTTPTransport(server: server, configuration: .init(authority: AuthorityPolicy(authorities: ["localhost"], origins: [], portPolicy: .boundListener), security: .loopbackDevelopment(owner), drainMilliseconds: 1000))
            let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy: .bufferingNewest(1))
            let listenerRun = Task { defer { ready.continuation.finish() }; try await listener.run { ready.continuation.yield($0) } }
            do {
                var iterator = ready.stream.makeAsyncIterator()
                guard let address = await iterator.next(), let endpoint = URL(string: "http://localhost:\(address.port)/mcp") else { throw WitnessFailure.unexpected("HTTP readiness") }
                let obs = Observation()
                try await exercise(client(HTTPClientTransport(endpoint: endpoint), obs), obs, label: "http-loopback")
                await listener.shutdown(); try await listenerRun.value
                let state = await listener.activity
                try require(state.connections == 0 && state.requests == 0, "HTTP joined ownership")
            } catch {
                let original = error
                await listener.shutdown(); listenerRun.cancel()
                if case .failure(let cleanup) = await listenerRun.result { FileHandle.standardError.write(Data("EXTENSION_LISTENER_CLEANUP_FAILURE \(cleanup)\n".utf8)) }
                throw original
            }
            await runtime.shutdown(); try await run.value
            let state = await server.activity
            let running = await runtime.isRunning
            try require(state.active == 0 && state.requests == 0 && state.bufferedBytes == 0 && state.eventBytes == 0 && !running, "joined runtime")
            print("EXTENSION_CONSUMER shutdown=joined owners=zero")
        } catch {
            let original = error
            do { try await first.close() } catch { FileHandle.standardError.write(Data("EXTENSION_FIRST_CLEANUP_FAILURE \(error)\n".utf8)) }
            do { try await second.close() } catch { FileHandle.standardError.write(Data("EXTENSION_SECOND_CLEANUP_FAILURE \(error)\n".utf8)) }
            await runtime.shutdown(); run.cancel()
            if case .failure(let cleanup) = await run.result { FileHandle.standardError.write(Data("EXTENSION_RUNTIME_CLEANUP_FAILURE \(cleanup)\n".utf8)) }
            throw original
        }
    }
}
