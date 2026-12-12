// SPDX-License-Identifier: Apache-2.0
import Foundation
import MCPClient
import MCPHTTPClient

// Common-path public import witness. No AsyncHTTPClient, NIO, JSON, or
// subprocess types are named. The host supplies the endpoint; no tool runs.
@main struct RC1MinimalHTTPConsumer {
    static func main() async throws {
        guard CommandLine.arguments.count == 2,
              let endpoint = URL(string: CommandLine.arguments[1]),
              endpoint.scheme == "https" || endpoint.scheme == "http" else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let client = Client(transport: HTTPClientTransport(endpoint: endpoint))
        let description = try await client.discover()
        guard description.supportedVersions.contains(Client.protocolVersion) else {
            throw ClientError.unsupportedProtocol(supported: description.supportedVersions)
        }
        print("MINIMAL_HTTP_CONSUMER discovery=ok")
    }
}
