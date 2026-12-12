// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPInProcess
import MCPHTTP
import MCPHTTPClient

private func json(_ text: String) throws -> JSON {
    try JSONParser().parseWithReport(Array(text.utf8)).result
}
private enum ConsumerFailure: Error { case unexpected(String) }
private func require(_ condition: Bool, _ message: String) throws {
    guard condition else { throw ConsumerFailure.unexpected(message) }
}
private func makeServer() async throws -> Server {
    let tool = ToolRegistration(definition:try json(#"{"name":"hello","inputSchema":{"type":"object"}}"#)) { _,_ in
        try json(#"{"resultType":"complete","content":[{"type":"text","text":"Hello from Core"}]}"#)
    }
    let resource = ResourceProvider(definition:try json(#"{"name":"greeting","uri":"demo://greeting"}"#)) { _,_ in
        try json(#"{"resultType":"complete","contents":[{"uri":"demo://greeting","text":"Hello"}]}"#)
    }
    let prompt = PromptProvider(definition:try json(#"{"name":"greet"}"#)) { _,_ in
        try json(#"{"resultType":"complete","messages":[{"role":"user","content":{"type":"text","text":"Hello"}}]}"#)
    }
    return try await Server.make(info:json(#"{"name":"external-consumer","version":"development"}"#),
        catalog:ServerCatalog(tools:[tool],resources:[resource],prompts:[prompt]),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("consumer"),material:Data(repeating:1,count:32))],
            active:ScalarText("consumer"),clock:{1000}))
}
private func exercise(_ client:Client, label:String) async throws {
    try require(try await client.discover().supportedVersions.contains("2026-07-28"),label+" discovery")
    try require(try await client.listTools().items.map(\.name) == ["hello"],label+" tools/list")
    let result = try await client.callTool("hello")
    try require(result.resultType == "complete" && !result.isError && result.text == "Hello from Core",label+" tools/call")
    try require(try await client.listResources().items.map(\.uri) == ["demo://greeting"],label+" resources/list")
    let contents = try await client.readResource("demo://greeting")
    try require(contents.count == 1 && String(decoding:contents[0].bytes,as:UTF8.self) == "Hello",label+" resources/read")
    try require(try await client.listPrompts().items.map(\.name) == ["greet"],label+" prompts/list")
    let prompt = try await client.getPrompt("greet")
    try require(prompt.messages.count == 1 && prompt.messages[0].content.text == "Hello",label+" prompts/get")
    print("EXTERNAL_CONSUMER \(label) discovery=ok tools=ok resources=ok prompts=ok")
}
@main struct RC1ExternalConsumer {
    static func main() async throws {
        let server = try await makeServer()
        let principal = VerifiedPrincipal(subject:ScalarText("consumer"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
        let session = try InProcessSession(server:server,principal:principal)
        do { try await exercise(Client(transport:session),label:"in-process"); try await session.close() }
        catch { let original = error; try? await session.close(); throw original }
        let transport = try HTTPTransport(server:server,configuration:.init(
            authority:AuthorityPolicy(authorities:["localhost"],origins:[],portPolicy:.boundListener),
            security:.loopbackDevelopment(principal),drainMilliseconds:1000))
        let ready = AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
        try await withThrowingTaskGroup(of:Void.self) { group in
            group.addTask { defer { ready.continuation.finish() }; try await transport.run { ready.continuation.yield($0) } }
            var iterator = ready.stream.makeAsyncIterator()
            guard let address = await iterator.next(), let endpoint = URL(string:"http://localhost:\(address.port)/mcp") else { throw ConsumerFailure.unexpected("HTTP readiness") }
            do {
                try await exercise(Client(transport:HTTPClientTransport(endpoint:endpoint)),label:"http-loopback")
                await transport.shutdown(); try await group.waitForAll()
            } catch { await transport.shutdown(); group.cancelAll(); _ = try? await group.waitForAll(); throw error }
        }
        let io = await transport.activity, activity = await server.activity
        try require(io.connections == 0 && io.requests == 0 && activity.active == 0 && activity.requests == 0,"joined ownership")
        print("EXTERNAL_CONSUMER shutdown=joined connections=0 requests=0")
    }
}
