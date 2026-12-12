// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Unresolvable until prepare.py binds an explicit candidate outside the SDK.
let package = Package(
    name: "RC1MinimalHTTPConsumer",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "MinimalRemoteClient", targets: ["MinimalRemoteClient"]),
        .executable(name: "MinimalHTTPProbe", targets: ["MinimalHTTPProbe"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-MCP-SDK.git", revision: "0000000000000000000000000000000000000000"),
    ],
    targets: [
        .target(name: "MinimalRemoteClient", dependencies: [
            .product(name: "MCPClient", package: "swift-mcp-sdk"),
            .product(name: "MCPHTTPClient", package: "swift-mcp-sdk"),
        ]),
        .executableTarget(name: "MinimalHTTPProbe", dependencies: ["MinimalRemoteClient"]),
    ],
    swiftLanguageModes: [.v6]
)
