// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
import MCPClient
import MCPServer
import MCPHTTP
import MCPHTTPClient
import MCPHTTPAuthorization
import MCPClientAuthorization

@main struct FloorProbe {
    static func main() async throws {
        try wireWitnesses()
        let key = try CursorProtector.Key(identifier: ScalarText("fixture"), material: Data(repeating: 7, count: 32))
        // Synthetic local witness only; never use this key or identity in a real host.
        let cursors = try CursorProtector(keys: [key], active: key.identifier, clock: { 0 })
        let info = try JSONParser().parse(#"{"name":"floor-probe","version":"1"}"#)
        let server = try await Server.make(info: info, catalog: ServerCatalog(), cursors: cursors)
        try require(server.configuration.activeRequests > 0, "core_server")
        pass("core_server")
        let endpoint = URL(string: "https://example.invalid/mcp")!
        let transport = HTTPClientTransport(endpoint: endpoint)
        let client = Client(transport: transport)
        withExtendedLifetime(client) {}
        try require(transport.endpoint == endpoint && transport.mirrorsToolParameters &&
                    Client.protocolVersion == "2026-07-28", "http_client")
        pass("http_client")
        let authority = try AuthorityPolicy(authorities: ["127.0.0.1"], origins: [], portPolicy: .boundListener)
        let principal = VerifiedPrincipal(subject: ScalarText("fixture"), issuer: ScalarText("local-fixture"),
                                          resource: ScalarText("probe"), scopes: [])
        let config = try HTTPTransport.Configuration(authority: authority, security: .loopbackDevelopment(principal))
        let listener = try HTTPTransport(server: server, configuration: config)
        let activity = await listener.activity
        try require(activity.connections == 0 && activity.requests == 0, "http_server")
        pass("http_server")
        let metadata = try await ProtectedResourceMetadata(resource: ScalarText(endpoint.absoluteString),
                                                            authorizationServers: ["https://auth.example.invalid"])
        try require(metadata.path == "/.well-known/oauth-protected-resource/mcp", "server_authorization")
        pass("server_authorization")
        let store = InMemoryTokenStore()
        let record = StoredAuthorization(issuer: "https://auth.example.invalid", resource: endpoint.absoluteString,
                                         clientID: "fixture", clientSecret: nil, authentication: .none,
                                         accessToken: "fixture-not-a-credential", refreshToken: nil, scopes: [], expiresAt: nil)
        await store.save(record, endpoint: endpoint)
        let loaded = await store.load(endpoint: endpoint)
        await store.delete(endpoint: endpoint)
        let removed = await store.load(endpoint: endpoint)
        try require(loaded == record && removed == nil, "client_token_store")
        pass("client_token_store")
        print("FLOOR_PROBE_PASS cases=14")
    }
}
