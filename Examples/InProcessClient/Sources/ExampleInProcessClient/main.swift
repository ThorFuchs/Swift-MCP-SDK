// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPInProcess

private func json(_ text: String) throws -> JSON {
    try JSONParser().parseWithReport(Array(text.utf8)).result
}

@main struct ExampleInProcessClient {
    static func main() async throws {
        let tool = ToolRegistration(definition:try json(#"{"name":"hello","inputSchema":{"type":"object"}}"#)) { _,_ in
            try json(#"{"resultType":"complete","content":[{"type":"text","text":"Hello from Core"}]}"#)
        }
        let server = try await Server.make(info:json(#"{"name":"in-process-example","version":"1"}"#),
            catalog:ServerCatalog(tools:[tool]),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("example"),material:Data(repeating:1,count:32))],
                active:ScalarText("example"),clock:{1000}))
        let principal = VerifiedPrincipal(subject:ScalarText("example"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
        let session = try InProcessSession(server:server,principal:principal)
        let client = Client(transport:session)
        do {
            let result = try await client.callTool("hello")
            guard result.resultType == "complete", !result.isError, result.text == "Hello from Core" else { throw CoreFailure.invalidInput }
            try await session.close()
            print("In-process Client and Server exchange succeeded")
        } catch {
            try await session.close()
            throw error
        }
    }
}
