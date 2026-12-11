// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Flat is the original experimental layout. Hierarchical uses the named-server
/// path rules of OpenAI MCPFS for bounded names, without OS mount semantics.
public enum NamespaceLayout: Sendable { case flat, hierarchical }

/// Independent implementation of the observable namespace contract of
/// openai/mcpfs@48b359f59fb58b7d679594d42dadaa205fd2e62c (Apache-2.0).
/// Overlong encoded names are rejected rather than hashed in this portable core.
public enum NamespaceProjection {
    public static func component(_ text: String) throws -> String {
        try encode(text.utf8)
    }

    private static func encode<C: Collection>(_ bytes: C) throws -> String where C.Element == UInt8 {
        if bytes.isEmpty { return "~empty" }
        guard bytes.count <= 255 else { throw FilesystemError.limitExceeded }
        let dots = bytes.elementsEqual([46]) || bytes.elementsEqual([46, 46])
        let hex = Array("0123456789ABCDEF".utf8)
        var result: [UInt8] = []
        for b in bytes {
            let literal = (48...57).contains(b) || (65...90).contains(b) || (97...122).contains(b)
                || b == 45 || b == 95 || (b == 46 && !dots)
            if literal { result.append(b) }
            else { result.append(contentsOf: [37, hex[Int(b >> 4)], hex[Int(b & 15)]]) }
            guard result.count <= 255 else { throw FilesystemError.limitExceeded }
        }
        return String(decoding: result, as: UTF8.self)
    }

    /// Preserve original spelling: no URL parsing, percent decoding, case folding,
    /// Unicode normalization, or dot-segment resolution.
    public static func uriComponents(_ uri: String) throws -> [String] {
        guard uri.utf8.count <= 3000 else { throw FilesystemError.limitExceeded }
        let bytes = Array(uri.utf8)
        guard let colon = bytes.firstIndex(of: 58) else { return ["~raw", try encode(bytes)] }
        var parts = [try encode(bytes[..<colon])]
        var rest = bytes[(colon + 1)...]
        if rest.starts(with: [47, 47]) { rest = rest.dropFirst(2) }
        else { parts.append("~opaque") }
        let end = rest.firstIndex(where: { $0 == 63 || $0 == 35 }) ?? rest.endIndex
        let suffix = rest[end...]
        let segments = rest[..<end].split(separator: 47, omittingEmptySubsequences: false)
        // Swift split on empty input can produce no segments; an empty path is a component.
        for segment in segments.isEmpty ? [rest[..<end]] : segments { parts.append(try encode(segment)) }
        if !suffix.isEmpty {
            let final = parts.removeLast() + "~suffix" + (try encode(suffix))
            guard final.utf8.count <= 255 else { throw FilesystemError.limitExceeded }
            parts.append(final)
        }
        guard parts.reduce(0, { $0 + $1.utf8.count + 1 }) <= 3000 else { throw FilesystemError.limitExceeded }
        return parts
    }

    struct Plan {
        let directories: [String]
        let files: [(path: String, item: Int)]
    }

    /// Plan only actual named-server paths; aliases retain the same item authority.
    /// Charge every unique directory and file path before retaining it. Final VFS
    /// admission also charges full paths, metadata and remote keys.
    static func plan(_ items: [CatalogItem], maximumNodes: Int, maximumBytes: Int) throws -> Plan {
        guard maximumNodes >= 0, maximumBytes >= 0, items.count <= maximumNodes else { throw FilesystemError.limitExceeded }
        var files: [String: Int] = [:], directories: Set<String> = []
        var bytes = 0, count = 0
        func reserve(_ path: String) throws {
            guard count < maximumNodes, path.utf8.count <= maximumBytes - bytes else { throw FilesystemError.limitExceeded }
            count += 1; bytes += path.utf8.count
        }
        func insert(_ parts: [String], item: Int) throws {
            var path = ""
            for (index, part) in parts.enumerated() {
                path += "/" + part
                guard path.utf8.count <= 3000 else { throw FilesystemError.limitExceeded }
                if index + 1 < parts.count {
                    if !directories.contains(path) { try reserve(path); directories.insert(path) }
                } else {
                    guard files[path] == nil else { throw FilesystemError.duplicateIdentity }
                    try reserve(path); files[path] = item
                }
            }
        }
        for (index, item) in items.enumerated() {
            try Task.checkCancellation()
            guard !item.key.isEmpty else { throw FilesystemError.invalidCatalog }
            switch item.kind {
            case .tool: try insert(["tools", component(item.key)], item: index)
            case .resource: try insert(["resources"] + uriComponents(item.key), item: index)
            case .skill:
                let uri = try uriComponents(item.key)
                try insert(["resources"] + uri, item: index)
                let skillPath = item.key.utf8.starts(with: "skill://".utf8)
                    ? Array(uri.dropFirst()) : ["~scheme"] + uri
                try insert(["skills"] + skillPath, item: index)
            }
        }
        var projected: [(path: String, item: Int)] = []
        for (path, item) in files {
            let leaf = directories.contains(path) ? path + "/~value" : path
            guard leaf.utf8.count <= 3000 else { throw FilesystemError.limitExceeded }
            // No remote component can use a literal tilde: ~value is reserved.
            if leaf != path {
                guard 7 <= maximumBytes - bytes else { throw FilesystemError.limitExceeded }
                bytes += 7
            }
            projected.append((leaf, item))
        }
        return Plan(directories: directories.sorted(), files: projected.sorted { $0.path < $1.path })
    }
}
