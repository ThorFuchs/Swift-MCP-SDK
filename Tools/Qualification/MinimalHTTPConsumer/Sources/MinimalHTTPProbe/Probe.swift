// SPDX-License-Identifier: Apache-2.0
import Foundation
import MinimalRemoteClient

@main struct MinimalHTTPProbe {
    static func main() async throws {
        guard CommandLine.arguments.count == 2,
              let endpoint = URL(string: CommandLine.arguments[1]) else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        _ = try await MinimalRemoteClient.discover(endpoint: endpoint)
        print("MINIMAL_HTTP_CONSUMER discovery=ok")
    }
}
