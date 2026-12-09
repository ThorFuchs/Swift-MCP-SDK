// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPInProcess

private enum WitnessFailure: Error { case unexpected(String) }
private func require(_ value: Bool, _ label: String) throws {
    guard value else { throw WitnessFailure.unexpected(label) }
}
private func json(_ text: String) throws -> JSON {
    try WireCodec.parse(Array(text.utf8), limits: .balanced).result
}
private func expectServerCode(_ expected: Int, _ operation: () async throws -> Void) async throws {
    do {
        try await operation()
        throw WitnessFailure.unexpected("expected server rejection")
    } catch ClientError.server(let code, _, _) {
        try require(code == expected, "wrong protocol error")
    }
}

// One explicit authored contract. Neither Codable nor a model guide is the
// source of schema constraints. No automatic discovery-to-execution.
private let typedDefinition = #"{"name":"typed","inputSchema":{"type":"object","properties":{"value":{"type":"integer","minimum":0},"note":{"type":["string","null"]}},"required":["value"],"additionalProperties":false},"outputSchema":{"type":"object","properties":{"value":{"type":"integer"},"note":{"type":["string","null"]}},"required":["value"],"additionalProperties":false}}"#
private struct Arguments: Codable, Sendable, Equatable { let value: Int64; let note: String? }
private struct WrongArguments: Decodable, Sendable { let value: String }
private struct TextResource: Encodable, Sendable { let uri: String; let text: String; let mimeType = "text/plain" }
private struct ResourceReply: Encodable, Sendable {
    let resultType = "complete"
    let contents: [TextResource]
}
private struct PromptArguments: Decodable, Sendable { let topic: String }
private struct TextBlock: Encodable, Sendable { let type = "text"; let text: String }
private struct PromptMessageReply: Encodable, Sendable { let role = "user"; let content: TextBlock }
private struct PromptReply: Encodable, Sendable { let resultType = "complete"; let messages: [PromptMessageReply] }

private final class Calls: Sendable {
    private let counts = Mutex<[String: Int]>([:])
    func increment(_ name: String) { counts.withLock { $0[name, default: 0] += 1 } }
    func count(_ name: String) -> Int { counts.withLock { $0[name, default: 0] } }
}

private func makeServer(_ calls: Calls) async throws -> Server {
    let typed = ToolRegistration.typed(definition: try json(typedDefinition), input: Arguments.self) { input, _ in
        calls.increment("typed")
        return input
    }
    let mismatch = ToolRegistration.typed(definition: try json(typedDefinition.replacingOccurrences(of: #""name":"typed""#, with: #""name":"mismatch""#)),
                                           input: WrongArguments.self) { input, _ in
        calls.increment("mismatch")
        return input.value
    }
    let wrongOutput = ToolRegistration.typed(definition: try json(typedDefinition.replacingOccurrences(of: #""name":"typed""#, with: #""name":"wrong_output""#)),
                                              input: Arguments.self) { _, _ in
        calls.increment("wrong_output")
        return "not an object"
    }
    let appError = ToolRegistration(definition: try json(#"{"name":"app_error","inputSchema":{"type":"object"}}"#)) { _, _ in
        calls.increment("app_error")
        return try json(#"{"resultType":"complete","isError":true,"content":[{"type":"text","text":"domain rejection"}]}"#)
    }
    let resource = ResourceProvider.typed(definition: try json(#"{"name":"typedResource","uri":"demo://typed"}"#)) { uri, _ in
        ResourceReply(contents: [.init(uri: uri, text: "typed resource")])
    }
    let prompt = PromptProvider.typed(definition: try json(#"{"name":"typedPrompt","arguments":[{"name":"topic","required":true}]}"#),
                                      input: PromptArguments.self) { arguments, _ in
        PromptReply(messages: [.init(content: .init(text: arguments.topic))])
    }
    return try await Server.make(info: json(#"{"name":"typed-consumer","version":"development"}"#),
        catalog: ServerCatalog(tools: [typed, mismatch, wrongOutput, appError], resources: [resource], prompts: [prompt]),
        cursors: CursorProtector(keys: [.init(identifier: ScalarText("consumer"), material: Data(repeating: 1, count: 32))],
                                 active: ScalarText("consumer"), clock: { 1000 }),
        configuration: ServerConfiguration(pageEntries: 1))
}

private func listBounded(_ client: Client, limits: JSONLimits) async throws -> [MCPClient.Tool] {
    // Precharge each configured parse/encode work envelope; this is a finite
    // host walk, not a measured bound on backend/provider/schema work.
    let (perPage, overflow) = limits[.workUnits].multipliedReportingOverflow(by: 2)
    guard !overflow, perPage > 0 else { throw CatalogWalkBudget.Failure.limit }
    let (total, totalOverflow) = perPage.multipliedReportingOverflow(by: 8)
    guard !totalOverflow else { throw CatalogWalkBudget.Failure.limit }
    var budget = CatalogWalkBudget(maximumPages: 8, maximumItems: 8, maximumBytes: 1_048_576,
                                   maximumWork: total, perPageWork: perPage)
    var cursor: String?, tools: [MCPClient.Tool] = []
    repeat {
        try budget.beginPage()
        let page = try await client.listTools(cursor: cursor)
        guard let observed = page.raw.objectValue?["tools"]?.arrayValue else {
            throw WitnessFailure.unexpected("raw tools page")
        }
        let encoded = try WireCodec.write(page.raw, limits: limits).result
        try budget.acceptPage(itemCount: observed.count, serializedBytes: encoded.count, nextCursor: page.nextCursor)
        tools.append(contentsOf: page.items)
        cursor = page.nextCursor
    } while !budget.complete
    try require(budget.pages == 4 && budget.items == 4, "four actual catalog pages")
    return tools
}

private func exercise(_ client: Client, calls: Calls, limits: JSONLimits) async throws {
    try require(try await client.discover().supportedVersions.contains("2026-07-28"), "typed discovery")
    let tools = try await listBounded(client, limits: limits)
    try require(Set(tools.map { ScalarText($0.name) }) == Set(["typed", "mismatch", "wrong_output", "app_error"].map(ScalarText.init)),
                "bounded catalog, no execution")
    try require(calls.count("typed") == 0 && calls.count("mismatch") == 0 && calls.count("wrong_output") == 0, "discovery is not execution")
    guard let selected = tools.first(where: { ScalarText($0.name) == ScalarText("typed") }) else {
        throw WitnessFailure.unexpected("missing selected tool")
    }
    let definition = try json(typedDefinition)
    try require(selected.raw == definition && selected.inputSchema == definition.objectValue?["inputSchema"]
                && selected.outputSchema == definition.objectValue?["outputSchema"], "exact original schemas")
    let input = Arguments(value: 9_007_199_254_740_993, note: "typed")
    let encoded = try JSONValueEncoder(options: .init(limits: limits)).encodeWithReport(input).result
    let result = try await client.callTool(selected.name, arguments: encoded)
    // Decode only the actual canonical call's complete, non-error result.
    // The known catalog output schema was validated by the same Client.
    guard result.resultType == "complete", !result.isError, let structured = result.structuredContent else {
        throw WitnessFailure.unexpected("not successful structured output")
    }
    let decoded = try JSONValueDecoder(options: .init(limits: limits)).decodeWithReport(Arguments.self, from: structured).result
    try require(decoded == input && result.raw.objectValue?["structuredContent"] == structured && calls.count("typed") == 1,
                "exact Codable roundtrip and retained raw result")

    // Raw arguments and schemas, not Codable defaults, govern wire admission.
    for bad in [try json("{}"), try json(#"{"value":null}"#), try json(#"{"value":"wrong"}"#), try json(#"{"value":-1}"#)] {
        try await expectServerCode(ClientError.Code.invalidParams) { _ = try await client.callTool("typed", arguments: bad) }
    }
    try await expectServerCode(ClientError.Code.invalidParams) { _ = try await client.callTool("typed") }
    try require(calls.count("typed") == 1, "invalid and absent arguments did not execute")
    let nullable = try await client.callTool("typed", arguments: json(#"{"value":7,"note":null}"#))
    guard let nullValue = nullable.structuredContent, !nullable.isError, nullable.resultType == "complete" else {
        throw WitnessFailure.unexpected("nullable input")
    }
    let optional = try JSONValueDecoder(options: .init(limits: limits)).decodeWithReport(Arguments.self, from: nullValue).result
    try require(optional == Arguments(value: 7, note: nil) && calls.count("typed") == 2, "explicit nested null accepted, typed optional")
    // Do not claim that Codable preserves absent-vs-null representation.

    try await expectServerCode(ClientError.Code.internalError) { _ = try await client.callTool("mismatch", arguments: encoded) }
    try require(calls.count("mismatch") == 0, "schema-valid input that cannot decode did not reach provider")
    try await expectServerCode(ClientError.Code.internalError) { _ = try await client.callTool("wrong_output", arguments: encoded) }
    try require(calls.count("wrong_output") == 1, "wrong output rejected, not replayed")
    let failed = try await client.callTool("app_error")
    try require(failed.resultType == "complete" && failed.isError && failed.text == "domain rejection"
                && failed.structuredContent == nil && calls.count("app_error") == 1, "application error not protocol failure")

    let resource = try await client.readResource("demo://typed")
    try require(resource == [.text(uri: "demo://typed", mimeType: "text/plain", text: "typed resource")], "typed resource")
    let prompt = try await client.getPrompt("typedPrompt", arguments: ["topic": "topic value"])
    try require(prompt.messages.count == 1 && prompt.messages[0].role == .user
                && prompt.messages[0].content.text == "topic value"
                && prompt.raw.objectValue?["messages"]?.arrayValue?.count == 1, "typed prompt and raw envelope")
    print("TYPED_CONSUMER catalog=bounded input=validated output=validated exactInteger=ok errors=distinct resources=typed prompts=typed")
}

@main struct RC1TypedConsumer {
    static func main() async throws {
        let calls = Calls(), limits = JSONLimits.balanced
        let server = try await makeServer(calls)
        let principal = VerifiedPrincipal(subject: ScalarText("consumer"), issuer: ScalarText("host"), resource: ScalarText("local"), scopes: [])
        let session = try InProcessSession(server: server, principal: principal)
        let client = Client(transport: session, configuration: .init(limits: limits))
        do {
            try await exercise(client, calls: calls, limits: limits)
            try await session.close()
        } catch {
            let original = error
            try? await session.close()
            throw original
        }
        let activity = await server.activity
        try require(activity.active == 0 && activity.requests == 0 && activity.leases == 0, "joined server ownership")
        print("TYPED_CONSUMER shutdown=joined requests=0")
    }
}
