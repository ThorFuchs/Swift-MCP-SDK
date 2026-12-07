// SPDX-License-Identifier: Apache-2.0
// U01: local, dependency-free inventory validator; not an MCP implementation.
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

private struct Failure: Error, CustomStringConvertible {
    let description: String
}
private func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw Failure(description: message) }
}
private func sha(_ value: String) -> Bool {
    value.utf8.count == 40 && value.utf8.allSatisfy {
        (48...57).contains($0) || (97...102).contains($0)
    }
}
private struct Library: Decodable {
    let name: String
    let targets: [String]
}
private struct Pin: Decodable, Equatable {
    let identity: String
    let kind: String
    let location: String
    let state: [String: String]
}
private struct Donor: Decodable {
    let role: String
    let repo: String
    let commit: String
    let tree: String
    let manifest_blob: String
    let lock_blob: String
    let products: [Library]
    let pins: [Pin]
    let tree_inventory: String
    let tree_entries: Int
    let blob_entries: Int
}
private struct Inventory: Decodable {
    let schema: Int
    let status: String
    let donors: [Donor]
    let existing_products: Int
    let planned_products: [String]
    let external_identity_count_before_resolution: Int
}
private struct Entry: Decodable {
    let path: String
    let mode: String
    let type: String
    let sha: String
}
private struct TreeInventory: Decodable {
    let schema: Int
    let repository: String
    let commit: String
    let tree: String
    let entries: [Entry]
}
private struct Product: Decodable {
    let name: String
    let targets: [String]
    let owner: String
    let status: String
    let capability: String
}
private struct Profile: Decodable {
    let id: String
    let platforms: [String]
    let transports: [String]
}
private struct PlatformContract: Decodable {
    let swift_tools: String
    let swift_language_mode: String
    let macos: String
    let ios: String
    let linux_distribution: String
    let linux_architectures: [String]
}
private struct Registry: Decodable {
    let schema: Int
    let status: String
    let platform_contract: PlatformContract
    let required_deployment_profiles: [Profile]
    let products: [Product]
}
private struct Delta: Decodable {
    let identity: String
    let from: [String: String]
    let to: [String: String]
}
private struct Graph: Decodable {
    let schema: Int
    let status: String
    let control_pins: [Pin]
    let planned_deltas: [Delta]
}

private func check(root: URL) throws {
    func read<T: Decodable>(_ path: String, as type: T.Type) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: root.appendingPathComponent(path)))
    }
    let inventory = try read("Docs/Migration/donor-inventory.json", as: Inventory.self)
    let registry = try read("Docs/Architecture/products.json", as: Registry.self)
    let graph = try read("Docs/Architecture/dependency-plan.json", as: Graph.self)
    try require(inventory.schema == 1 && registry.schema == 1 && graph.schema == 1, "unsupported schema")
    try require(inventory.status == "INVENTORY_CAPTURED_NOT_BACKED_UP", "unexpected inventory state")
    try require(["PLANNED_NOT_ADVERTISED", "INTEGRATED_DEVELOPMENT"].contains(registry.status), "unexpected product state")
    try require(graph.status == "NOT_RESOLVED_NOT_ADMITTED", "unexpected graph state")
    try require(inventory.donors.map(\.role) == ["core", "http"], "unexpected donor roles")
    let core = inventory.donors[0]
    let http = inventory.donors[1]
    try require(core.repo == "ThorFuchs/Swift-MCP-Server" && http.repo == "ThorFuchs/Swift-MCP-Server-HTTP", "wrong donor repositories")
    for donor in inventory.donors {
        try require([donor.commit, donor.tree, donor.manifest_blob, donor.lock_blob].allSatisfy(sha), "invalid donor SHA")
        let path = "Docs/Migration/Inventory/\(donor.role)-tree.json"
        try require(donor.tree_inventory == path, "unexpected inventory path")
        let tree = try read(path, as: TreeInventory.self)
        try require(tree.schema == 1 && tree.repository == donor.repo && tree.commit == donor.commit && tree.tree == donor.tree, "wrong tree identity")
        try require(tree.entries.count == donor.tree_entries && tree.entries.filter { $0.type == "blob" }.count == donor.blob_entries, "tree inventory count mismatch")
        try require(Set(tree.entries.map(\.path)).count == tree.entries.count && tree.entries.allSatisfy { sha($0.sha) }, "invalid or duplicate tree entry")
        try require(tree.entries.first { $0.path == "Package.swift" }?.sha == donor.manifest_blob, "manifest receipt mismatch")
        try require(tree.entries.first { $0.path == "Package.resolved" }?.sha == donor.lock_blob, "lock receipt mismatch")
        try require(Set(donor.pins.map(\.identity)).count == donor.pins.count, "duplicate donor pin")
        try require(donor.pins.allSatisfy { sha($0.state["revision"] ?? "") }, "invalid donor pin")
    }
    try require(core.products.count == 15 && http.products.count == 4 && inventory.existing_products == 19, "donor product count")
    try require(core.pins.count == 13 && http.pins.count == 29, "donor pin count")
    let names = registry.products.map(\.name)
    try require(names.count == 20 && Set(names).count == 20 && names == inventory.planned_products, "product registry mismatch")
    for donor in inventory.donors {
        let imported = registry.products.filter { $0.owner == donor.role }
        try require(imported.count == donor.products.count, "donor registry count")
        for library in donor.products {
            try require(imported.contains { $0.name == library.name && $0.targets == library.targets && ["NOT_IMPORTED", "IMPORTED_DEVELOPMENT"].contains($0.status) }, "missing donor library \(library.name)")
        }
    }
    let planned = registry.products.filter { $0.owner == "unified" }
    try require(planned.count == 1 && planned.first?.name == "MCPInProcess" && planned.first?.targets == ["MCPInProcess"] && ["PLANNED_NEW", "PUBLIC_DEVELOPMENT"].contains(planned.first?.status ?? ""), "new product mismatch")
    let desktop = registry.products.filter { $0.capability == "desktop_only" }.map(\.name)
    try require(Set(desktop) == ["MCPStdio", "MCPClientStdio", "MCPServiceLifecycle"], "desktop capability mismatch")
    let foreground = registry.products.filter { $0.capability == "mobile_foreground_only_on_ios" }.map(\.name)
    try require(Set(foreground) == ["MCPHTTP", "MCPHTTPAuthorization"], "mobile server capability mismatch")
    let contract = registry.platform_contract
    try require(contract.swift_tools == "6.4" && contract.swift_language_mode == "6" && contract.macos == "15.0" && contract.ios == "18.0" && contract.linux_distribution == "Ubuntu" && contract.linux_architectures == ["arm64", "x86_64"], "platform contract mismatch")
    try require(registry.required_deployment_profiles.map(\.id) == ["A", "B", "C", "D"], "deployment profile mismatch")
    try require(registry.required_deployment_profiles.allSatisfy { !$0.platforms.isEmpty && !$0.transports.isEmpty }, "empty deployment profile")
    let expected = http.pins.filter { $0.identity != "swift-mcp-server" }
    try require(expected.count == 28 && inventory.external_identity_count_before_resolution == 28 && graph.control_pins == expected, "control graph is not exact donor projection")
    try require(Set(core.pins.map(\.identity)).isSubset(of: Set(expected.map(\.identity))), "Core identities missing from projected graph")
    let expectedDeltas: Set<String> = ["swift-sqlite", "swift-json", "swift-collections", "swift-async-algorithms", "swift-http-server"]
    try require(graph.planned_deltas.count == expectedDeltas.count && Set(graph.planned_deltas.map(\.identity)) == expectedDeltas, "dependency delta inventory mismatch")
    for delta in graph.planned_deltas {
        try require(expected.first { $0.identity == delta.identity }?.state == delta.from, "delta baseline mismatch")
        try require(sha(delta.to["revision"] ?? "") && delta.to["version"] != nil && delta.to["branch"] == nil, "invalid candidate version record")
    }
    print("PASS_U01_SCAFFOLD_METADATA donors=2 entries=\(core.tree_entries + http.tree_entries) products=20 external_control_pins=28 planned_deltas=5")
    print("NOT_EVALUATED: Git object custody, SwiftPM dependency resolution, platform/runtime qualification, donor transplantation, RC1.")
}
do {
    try require(CommandLine.arguments.count == 2, "usage: sdk-scaffold-check /absolute/repository/path")
    try check(root: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true))
} catch {
    FileHandle.standardError.write(Data("FAIL_U01_SCAFFOLD_METADATA: \(error)\n".utf8))
    exit(1)
}
