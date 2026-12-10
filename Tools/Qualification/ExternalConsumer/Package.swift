// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Copy this package outside the SDK checkout before resolving and executing it.
// Template only: prepare.py replaces the zero revision with an explicit clean
// checkout identity. Never resolve this unprepared template.
let package = Package(
    name: "RC1ExternalConsumer",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-MCP-SDK.git", revision: "0000000000000000000000000000000000000000"),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", exact: "1.11.0"),
        // Host-owned HTTPClient uses the already locked SDK dependency; no root pin changes.
        .package(url: "https://github.com/swift-server/async-http-client.git", exact: "1.35.0"),
    ],
    targets: [.executableTarget(name: "RC1ExternalConsumer", dependencies: [
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "swift-mcp-sdk"),
        .product(name: "MCPServer", package: "swift-mcp-sdk"),
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPInProcess", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTP", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTPClient", package: "swift-mcp-sdk"),
    ]), .executableTarget(name: "RC1StdioConsumer", dependencies: [
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "swift-mcp-sdk"),
        .product(name: "MCPServer", package: "swift-mcp-sdk"),
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPStdio", package: "swift-mcp-sdk"),
        .product(name: "MCPClientStdio", package: "swift-mcp-sdk"),
    ]), .executableTarget(name: "RC1ExtensionConsumer", dependencies: [
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "swift-mcp-sdk"),
        .product(name: "MCPServer", package: "swift-mcp-sdk"),
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPInProcess", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTP", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPTasks", package: "swift-mcp-sdk"),
        .product(name: "MCPTasksClient", package: "swift-mcp-sdk"),
        .product(name: "MCPTasksSQLite", package: "swift-mcp-sdk"),
        .product(name: "MCPSkills", package: "swift-mcp-sdk"),
        .product(name: "MCPSkillsClient", package: "swift-mcp-sdk"),
    ]), .executableTarget(name: "RC1HTTPSConsumer", dependencies: [
        .product(name: "AsyncHTTPClient", package: "async-http-client"),
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "swift-mcp-sdk"),
        .product(name: "MCPServer", package: "swift-mcp-sdk"),
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTP", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTPAuthorization", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPClientAuthorization", package: "swift-mcp-sdk"),
    ]), .executableTarget(name: "RC1TypedConsumer", dependencies: [
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "swift-mcp-sdk"),
        .product(name: "MCPServer", package: "swift-mcp-sdk"),
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPInProcess", package: "swift-mcp-sdk"),
    ]), .executableTarget(name: "RC1MinimalHTTPConsumer", dependencies: [
        .product(name: "MCPClient", package: "swift-mcp-sdk"),
        .product(name: "MCPHTTPClient", package: "swift-mcp-sdk"),
    ])],
    swiftLanguageModes: [.v6]
)
