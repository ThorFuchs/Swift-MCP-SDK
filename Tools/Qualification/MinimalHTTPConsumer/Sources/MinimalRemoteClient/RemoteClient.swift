// SPDX-License-Identifier: Apache-2.0
import Foundation
import MCPClient
import MCPHTTPClient

/// The same portable library target is the minimal desktop and mobile
/// compile/link witness. A signed mobile host owns invocation and lifecycle.
public enum MinimalRemoteClient {
    public static func discover(endpoint: URL) async throws -> ServerDescription {
        guard endpoint.scheme == "https" || endpoint.scheme == "http" else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        let client = Client(transport: HTTPClientTransport(endpoint: endpoint))
        let description = try await client.discover()
        guard description.supportedVersions.contains(Client.protocolVersion) else {
            throw ClientError.unsupportedProtocol(supported: description.supportedVersions)
        }
        return description
    }
}
