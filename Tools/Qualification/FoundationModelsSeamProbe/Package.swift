// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Deliberately separate 27+ host probe. Never a portable SDK dependency.
let package = Package(
    name: "RC1FoundationModelsSeamProbe",
    platforms: [.macOS("27.0"), .iOS("27.0")],
    dependencies: [
        .package(name: "Swift-MCP-SDK", path: "../../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", exact: "1.11.0")
    ],
    targets: [.executableTarget(name: "MFSeamProbe", dependencies: [
        .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
        .product(name: "MCPClient", package: "Swift-MCP-SDK"),
        .product(name: "MCPServer", package: "Swift-MCP-SDK"),
        .product(name: "MCPInProcess", package: "Swift-MCP-SDK"),
        .product(name: "JSON", package: "swift-json")
    ])],
    swiftLanguageModes: [.v6]
)
