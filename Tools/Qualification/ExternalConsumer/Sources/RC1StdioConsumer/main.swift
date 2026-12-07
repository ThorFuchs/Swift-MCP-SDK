// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPStdio
import MCPClientStdio

private enum WitnessFailure: Error { case unexpected(String) }
private func require(_ condition: Bool, _ message: String) throws {
    guard condition else { throw WitnessFailure.unexpected(message) }
}
private func json(_ text: String) throws -> JSON {
    try JSONParser().parseWithReport(Array(text.utf8)).result
}
private func diagnostic(_ text: String) {
    FileHandle.standardError.write(Data((text + "\n").utf8))
}
private actor PairGate {
    private var fastStarted = false
    func startFast() { fastStarted = true }
    func awaitFast() async throws {
        let end = ContinuousClock.now.advanced(by:.seconds(20))
        while !fastStarted {
            guard ContinuousClock.now < end else { throw WitnessFailure.unexpected("correlation gate timeout") }
            try await Task.sleep(for:.milliseconds(10))
        }
    }
}
private func server() async throws -> Server {
    let gate = PairGate()
    let slow = ToolRegistration(definition:try json(#"{"name":"slow-pair","inputSchema":{"type":"object"}}"#)) { _,_ in
        try await gate.awaitFast()
        try await Task.sleep(for:.milliseconds(200))
        return try json(#"{"resultType":"complete","content":[{"type":"text","text":"slow-result"}]}"#)
    }
    let fast = ToolRegistration(definition:try json(#"{"name":"fast-pair","inputSchema":{"type":"object"}}"#)) { _,_ in
        await gate.startFast()
        return try json(#"{"resultType":"complete","content":[{"type":"text","text":"fast-result"}]}"#)
    }
    let wait = ToolRegistration(definition:try json(#"{"name":"wait-for-cancel","inputSchema":{"type":"object"}}"#)) { _,context in
        diagnostic("STDIO_PROVIDER_WAITING")
        do {
            while true { try context.checkCancellation(); try await Task.sleep(for:.milliseconds(10)) }
        } catch { diagnostic("STDIO_PROVIDER_CANCELLED"); throw error }
    }
    let resource = ResourceProvider(definition:try json(#"{"name":"greeting","uri":"demo://greeting"}"#)) { _,_ in
        try json(#"{"resultType":"complete","contents":[{"uri":"demo://greeting","text":"Hello"}]}"#)
    }
    let prompt = PromptProvider(definition:try json(#"{"name":"greet"}"#)) { _,_ in
        try json(#"{"resultType":"complete","messages":[{"role":"user","content":{"type":"text","text":"Hello"}}]}"#)
    }
    return try await Server.make(info:json(#"{"name":"external-stdio","version":"development"}"#),
        catalog:ServerCatalog(tools:[slow,fast,wait],resources:[resource],prompts:[prompt]),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("consumer"),material:Data(repeating:1,count:32))],
            active:ScalarText("consumer"),clock:{1000}))
}
private func serverMain() async throws {
    let core=try await server()
    let principal=VerifiedPrincipal(subject:ScalarText("stdio-consumer"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
    let transport=try StdioTransport(input:.standardInput,output:.standardOutput,inputOwnership:.owned,outputOwnership:.owned,
        policy:.init(workers:4,drainMilliseconds:1000))
    diagnostic("STDIO_SERVER_READY")
    try await transport.run(server:core,principal:principal,origin:ScalarText("external-stdio"))
    let stats=transport.statistics, activity=await core.activity
    try require(stats.phase == .stopped && stats.writerBytes == 0 && activity.active == 0 && activity.requests == 0 && activity.bufferedBytes == 0 && activity.eventBytes == 0,"server ownership")
    diagnostic("STDIO_SERVER_STOPPED phase=stopped writerBytes=0 active=0 requests=0 buffered=0 events=0")
}
private func waitFor(_ predicate: @escaping @Sendable () -> Bool, label:String) async throws {
    let end=ContinuousClock.now.advanced(by:.seconds(60))
    while !predicate() {
        guard ContinuousClock.now < end else { throw WitnessFailure.unexpected(label+" timeout") }
        try await Task.sleep(for:.milliseconds(10))
    }
}
private func clientMain() async throws {
    let executable=URL(fileURLWithPath:CommandLine.arguments[0]).standardizedFileURL
    let notices=Mutex<[String]>([])
    let transport=StdioClientTransport(configuration:.init(executable:.name(executable.lastPathComponent),arguments:["--server"],
        environment:["PATH":executable.deletingLastPathComponent().path],
        standardError:{ line in notices.withLock { $0.append(line) } }))
    let running=Task { try await transport.run() }
    let client=Client(transport:transport)
    do {
        let end=ContinuousClock.now.advanced(by:.seconds(60))
        while true {
            do { try require(try await client.discover().supportedVersions.contains("2026-07-28"),"discovery"); break }
            catch StdioClientTransportError.notRunning where ContinuousClock.now < end { try await Task.sleep(for:.milliseconds(20)) }
        }
        try require(Set(try await client.listTools().items.map(\.name)) == Set(["slow-pair","fast-pair","wait-for-cancel"]),"tools/list")
        try require(try await client.listResources().items.map(\.uri) == ["demo://greeting"],"resources/list")
        let contents=try await client.readResource("demo://greeting")
        try require(contents.count == 1 && String(decoding:contents[0].bytes,as:UTF8.self) == "Hello","resources/read")
        try require(try await client.listPrompts().items.map(\.name) == ["greet"],"prompts/list")
        let prompt=try await client.getPrompt("greet")
        try require(prompt.messages.count == 1 && prompt.messages[0].content.text == "Hello","prompts/get")
        let paired=try await withThrowingTaskGroup(of:(String,String).self,returning:[String].self) { group in
            group.addTask { ("slow",try await client.callTool("slow-pair").text) }
            group.addTask { ("fast",try await client.callTool("fast-pair").text) }
            var order:[String]=[]
            for try await (name,text) in group {
                try require(text == name+"-result","response correlation for "+name)
                order.append(name)
            }
            return order
        }
        try require(paired == ["fast","slow"],"out-of-order response correlation")
        let pending=Task { try await client.callTool("wait-for-cancel") }
        try await waitFor({ notices.withLock { $0.contains("STDIO_PROVIDER_WAITING") } },label:"provider start")
        pending.cancel()
        do { _ = try await pending.value; throw WitnessFailure.unexpected("cancelled call succeeded") }
        catch is CancellationError {}
        try await waitFor({ notices.withLock { $0.contains("STDIO_PROVIDER_CANCELLED") } },label:"provider cancellation")
        try require(try await client.listPrompts().items.map(\.name) == ["greet"],"channel after cancellation")
        transport.shutdown(); try await running.value
        let lines=notices.withLock { $0 }
        try require(lines.contains("STDIO_SERVER_READY") && lines.contains("STDIO_SERVER_STOPPED phase=stopped writerBytes=0 active=0 requests=0 buffered=0 events=0"),"stderr and joined server")
        do { _ = try await client.listTools(); throw WitnessFailure.unexpected("exchange after shutdown succeeded") }
        catch StdioClientTransportError.notRunning {}
        print("STDIO_CONSUMER discovery=ok tools=ok resources=ok prompts=ok correlation=out-of-order cancellation=joined")
        print("STDIO_CONSUMER child=exit0 stderr=separate writerBytes=0 active=0 requests=0 buffered=0 events=0")
    } catch {
        let original=error
        transport.shutdown(); running.cancel()
        do { try await running.value } catch is CancellationError {} catch { diagnostic("STDIO_CLIENT_CLEANUP_FAILED \(error)") }
        throw original
    }
}
@main struct RC1StdioConsumer {
    static func main() async {
        do { if CommandLine.arguments.dropFirst().contains("--server") { try await serverMain() } else { try await clientMain() } }
        catch { diagnostic("STDIO_WITNESS_FAILED \(error)"); exit(1) }
    }
}
