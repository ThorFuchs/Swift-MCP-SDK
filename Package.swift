// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0

import PackageDescription

// U01 scaffold only. The planned SDK library products are registered in
// Docs/Architecture/products.json. Add each real target and its tests only
// after donor provenance and dependency admission; no placeholder libraries.
let package = Package(
    name: "Swift-MCP-SDK",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        // Temporary internal qualification tool, not an SDK library product.
        .executable(name: "sdk-scaffold-check", targets: ["SDKScaffoldCheck"]),
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "SDKScaffoldCheck",
            path: "Tools/ScaffoldCheck"
        ),
    ],
    swiftLanguageModes: [.v6]
)
