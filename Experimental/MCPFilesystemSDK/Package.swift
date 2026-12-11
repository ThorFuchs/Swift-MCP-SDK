// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// An independent SDK consumer. Never a dependency of the RC1 package.
let package = Package(
    name: "MCPFilesystemSDK",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "MCPFilesystemSDK", targets: ["MCPFilesystemSDK"])],
    dependencies: [
        .package(name: "MCPFilesystem", path: "../MCPFilesystem"),
        .package(name: "Swift-MCP-SDK", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "1.11.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", from: "5.2.0"),
    ],
    targets: [
        .target(name: "MCPFilesystemSDK", dependencies: [
            .product(name: "MCPFilesystem", package: "MCPFilesystem"),
            .product(name: "MCPClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPSkillsClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
            .product(name: "JSON", package: "swift-json"),
            .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
        ]),
        .testTarget(name: "MCPFilesystemSDKTests", dependencies: [
            "MCPFilesystemSDK",
            .product(name: "MCPFilesystem", package: "MCPFilesystem"),
            .product(name: "MCPClient", package: "Swift-MCP-SDK"),
            .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
            .product(name: "MCPServer", package: "Swift-MCP-SDK"),
            .product(name: "MCPInProcess", package: "Swift-MCP-SDK"),
            .product(name: "MCPSkills", package: "Swift-MCP-SDK"),
            .product(name: "JSON", package: "swift-json"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)

#if os(Linux)
// Fixture-only native executable. Do not import Linux headers on Apple hosts.
package.dependencies.append(.package(name: "MCPFilesystemLinux", path: "../MCPFilesystemLinux"))
package.products.append(.executable(name: "mcpfs-sdk-probe", targets: ["MCPFSInProcessProbe"]))
package.targets.append(.executableTarget(name: "MCPFSInProcessProbe", dependencies: [
    "MCPFilesystemSDK",
    .product(name: "MCPFilesystem", package: "MCPFilesystem"),
    .product(name: "MCPFilesystemLinux", package: "MCPFilesystemLinux"),
    .product(name: "MCPClient", package: "Swift-MCP-SDK"),
    .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
    .product(name: "MCPServer", package: "Swift-MCP-SDK"),
    .product(name: "MCPInProcess", package: "Swift-MCP-SDK"),
    .product(name: "MCPSkills", package: "Swift-MCP-SDK"),
    .product(name: "JSON", package: "swift-json"),
]))
#endif
