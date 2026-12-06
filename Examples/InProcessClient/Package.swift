// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// This consumer becomes buildable only after MCPInProcess product admission.
let package = Package(
    name: "ExampleInProcessClient",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "1.9.0"),
        .package(name: "Swift-MCP-SDK", path: "../.."),
    ],
    targets: [.executableTarget(name: "ExampleInProcessClient", dependencies: [
        .product(name: "JSON", package: "swift-json"),
        .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
        .product(name: "MCPServer", package: "Swift-MCP-SDK"),
        .product(name: "MCPClient", package: "Swift-MCP-SDK"),
        .product(name: "MCPInProcess", package: "Swift-MCP-SDK"),
    ])],
    swiftLanguageModes: [.v6]
)
