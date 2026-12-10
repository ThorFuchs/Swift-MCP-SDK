// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Separate host feasibility package, never a portable SDK target.
let package = Package(
    name: "RC1AppleAuthorizationConsumer",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "AppleAuthorizationProbe", targets: ["AppleAuthorizationProbe"]),
        .executable(name: "KeychainProbe", targets: ["KeychainProbe"]),
    ],
    dependencies: [.package(name: "Swift-MCP-SDK", path: "../../..")],
    targets: [
        .target(name: "AppleAuthorizationProbe", dependencies: [
            .product(name: "MCPClientAuthorization", package: "Swift-MCP-SDK")
        ]),
        .executableTarget(name: "KeychainProbe", dependencies: [
            "AppleAuthorizationProbe",
            .product(name: "MCPClientAuthorization", package: "Swift-MCP-SDK")
        ]),
    ],
    swiftLanguageModes: [.v6]
)
