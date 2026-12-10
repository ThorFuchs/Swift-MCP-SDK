// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription
let package = Package(
    name: "SwiftConformanceServer", platforms: [.macOS(.v15)],
    dependencies: [
        .package(name: "Swift-MCP-SDK", path: "../../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "1.11.0"),
        // FixtureRuntime uses CryptoKit on Apple and the compatible Crypto module on Linux.
        // This is a direct dependency of the fixture target, not an assumed transitive import.
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"5.0.0"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.16.1"),
        .package(url: "https://github.com/swift-server/async-http-client.git", from: "1.35.0"),
        .package(url: "https://github.com/swift-server/swift-service-lifecycle.git", from: "2.12.1"),
    ],
    targets: [
        .target(name: "ConformanceFixture", dependencies: [
            .product(name: "MCPTasks", package: "Swift-MCP-SDK"),
            .product(name: "MCPSkills", package: "Swift-MCP-SDK"),
            .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
            .product(name: "MCPServer", package: "Swift-MCP-SDK"),
            .product(name: "MCPHTTP", package: "Swift-MCP-SDK"),
            .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
            .product(name: "MCPServiceLifecycle", package: "Swift-MCP-SDK"),
            .product(name: "JSON", package: "swift-json"),
        ]),
        .executableTarget(name: "SwiftConformanceServer", dependencies: ["ConformanceFixture",
            .product(name: "MCPTasks", package: "Swift-MCP-SDK"),
            .product(name: "MCPSkills", package: "Swift-MCP-SDK"),
            .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
            .product(name: "MCPServiceLifecycle", package: "Swift-MCP-SDK"),
            .product(name: "MCPHTTP", package: "Swift-MCP-SDK"),
            .product(name: "Logging", package: "swift-log"),
        ]),
        .executableTarget(name: "SwiftConformanceClient", dependencies: [
            .product(name: "AsyncHTTPClient", package: "async-http-client"),
            .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
            .product(name: "MCPClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPSkillsClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPHTTPClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPClientAuthorization", package: "Swift-MCP-SDK"),
            .product(name: "JSON", package: "swift-json"),
        ]),
        .testTarget(name: "FixtureTests", dependencies: ["ConformanceFixture",
            .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
            .product(name: "MCPServer", package: "Swift-MCP-SDK"),
            .product(name: "MCPServerTesting", package: "Swift-MCP-SDK"),
            .product(name: "JSON", package: "swift-json"),
        ]),
    ], swiftLanguageModes: [.v6]
)
