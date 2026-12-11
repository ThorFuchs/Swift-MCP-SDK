// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum FilesystemError: Error, Equatable, Sendable {
    case invalidCatalog, duplicateIdentity, notFound, notDirectory, isDirectory
    case invalidHandle, invalidRange, limitExceeded, closed, notTool, denied
}

/// The backend owns protocol validation, authentication, lifetime and transport.
/// The projection never interprets JSON or retries a tool call.
public protocol FilesystemBackend: Sendable {
    func readResource(uri: String) async throws -> Data
    func readSkill(uri: String) async throws -> Data
    func callTool(name: String, arguments: Data) async throws -> ToolOutput
}

public extension FilesystemBackend {
    /// A backend without verified skill support must not fall through to a raw resource read.
    func readSkill(uri: String) async throws -> Data { throw FilesystemError.denied }
}

public struct ToolOutput: Sendable, Equatable {
    public let bytes: Data
    public let isError: Bool
    public init(bytes: Data, isError: Bool) { self.bytes = bytes; self.isError = isError }
}

public struct CatalogItem: Sendable {
    public enum Kind: String, Sendable { case resource, tool, skill }
    public let kind: Kind
    public let key: String
    /// Display metadata for a tool, not executable code. Resources ignore metadata.
    public let metadata: Data
    public init(kind: Kind, key: String, metadata: Data = Data()) {
        self.kind = kind; self.key = key; self.metadata = metadata
    }
}

public struct Mount: Sendable {
    public let name: String
    public let backend: any FilesystemBackend
    public let items: [CatalogItem]
    /// Host-owned allowlist of exact UTF-8 tool names. Empty means deny all.
    public let allowedTools: Set<Data>
    public init(name: String, backend: any FilesystemBackend, items: [CatalogItem],
                allowedTools: Set<Data> = []) {
        self.name = name; self.backend = backend; self.items = items; self.allowedTools = allowedTools
    }
}

public struct FilesystemLimits: Sendable {
    public let catalogEntries: Int, catalogBytes: Int, openHandles: Int
    public let fileBytes: Int, snapshotBytes: Int, concurrentCalls: Int, toolBytes: Int
    public init(catalogEntries: Int = 4096, catalogBytes: Int = 4_194_304, openHandles: Int = 64,
                fileBytes: Int = 1_048_576, snapshotBytes: Int = 16_777_216,
                concurrentCalls: Int = 4, toolBytes: Int = 1_048_576) {
        self.catalogEntries = catalogEntries; self.catalogBytes = catalogBytes; self.openHandles = openHandles
        self.fileBytes = fileBytes; self.snapshotBytes = snapshotBytes
        self.concurrentCalls = concurrentCalls; self.toolBytes = toolBytes
    }
}

public struct Entry: Sendable, Equatable {
    public enum Kind: Sendable { case directory, resource, tool, skill }
    public let path: String
    public let kind: Kind
    /// Exact remote identity; path aliases are NOT remote URIs or tool names.
    public let remoteKey: String?
}

public struct FileHandle: Hashable, Sendable {
    fileprivate let owner: UUID
    fileprivate let sequence: UInt64
}

/// A frozen catalog with lazy resource reads and immutable per-open snapshots.
/// This is an app-level experimental VFS, not a POSIX mount or an MCPFS ABI.
public actor VirtualFilesystem {
    private struct Node: Sendable {
        let entry: Entry
        let backend: (any FilesystemBackend)?
        let metadata: Data
        let invocationAllowed: Bool
    }
    private let nodes: [String: Node]
    private let children: [String: [Entry]]
    private let limits: FilesystemLimits
    private let owner = UUID()
    private var next: UInt64 = 0
    private var handles: [FileHandle: Data] = [:]
    private var pending = 0
    private var chargedBytes = 0
    private var calls = 0
    private var stopped = false

    public init(mounts: [Mount], limits: FilesystemLimits = .init()) throws {
        guard limits.catalogEntries > 0, limits.catalogBytes > 0, limits.openHandles > 0,
              limits.fileBytes > 0, limits.snapshotBytes >= limits.fileBytes,
              limits.concurrentCalls > 0, limits.toolBytes > 0 else { throw FilesystemError.invalidCatalog }
        var nodes: [String: Node] = [:], children: [String: [Entry]] = [:]
        var bytes = 0
        func add(_ path: String, _ parent: String?, _ kind: Entry.Kind, _ key: String? = nil,
                 _ backend: (any FilesystemBackend)? = nil, _ metadata: Data = Data(),
                 _ allowed: Bool = false) throws {
            guard nodes[path] == nil else { throw FilesystemError.duplicateIdentity }
            guard nodes.count < limits.catalogEntries else { throw FilesystemError.limitExceeded }
            for size in [path.utf8.count, key?.utf8.count ?? 0, metadata.count] {
                guard size <= limits.catalogBytes - bytes else { throw FilesystemError.limitExceeded }
                bytes += size
            }
            let entry = Entry(path: path, kind: kind, remoteKey: key)
            nodes[path] = Node(entry: entry, backend: backend, metadata: metadata, invocationAllowed: allowed)
            if kind == .directory { children[path] = [] }
            if let parent { children[parent, default: []].append(entry) }
        }
        try add("/", nil, .directory)
        for mount in mounts {
            let name = Array(mount.name.utf8)
            guard (1...64).contains(name.count), name.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95 }) else {
                throw FilesystemError.invalidCatalog
            }
            let root = "/" + mount.name
            try add(root, "/", .directory)
            guard mount.items.count <= limits.catalogEntries - nodes.count else { throw FilesystemError.limitExceeded }
            for (kind, folder, prefix) in [(CatalogItem.Kind.resource, "resources", "r"), (.tool, "tools", "t"), (.skill, "skills", "s")] {
                let directory = root + "/" + folder
                try add(directory, root, .directory)
                let items = mount.items.filter { $0.kind == kind }.sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
                var previous: Data?
                for (index, item) in items.enumerated() {
                    let identity = Data(item.key.utf8)
                    guard !identity.isEmpty else { throw FilesystemError.invalidCatalog }
                    guard identity != previous else { throw FilesystemError.duplicateIdentity }
                    previous = identity
                    // Bounded ASCII aliases, independent of Unicode normalization and path traversal.
                    let slug = String(decoding: identity.prefix(48).map { b in
                        (97...122).contains(b) || (48...57).contains(b) ? b : (65...90).contains(b) ? b + 32 : 45
                    }, as: UTF8.self)
                    let path = directory + "/" + prefix + "-" + String(index) + "-" + slug
                    let entryKind: Entry.Kind = switch kind { case .resource: .resource; case .tool: .tool; case .skill: .skill }
                    try add(path, directory, entryKind, item.key, mount.backend,
                            kind == .tool ? item.metadata : Data(), kind == .tool && mount.allowedTools.contains(identity))
                }
            }
        }
        self.nodes = nodes; self.children = children.mapValues { $0.sorted { $0.path < $1.path } }; self.limits = limits
    }

    private func live() throws { if stopped { throw FilesystemError.closed } }
    private func node(_ path: String) throws -> Node {
        try live()
        guard path.utf8.allSatisfy({ $0 < 128 }), let node = nodes[path] else { throw FilesystemError.notFound }
        return node
    }
    public func lookup(_ path: String) throws -> Entry { try node(path).entry }
    public func list(_ path: String) throws -> [Entry] {
        guard try node(path).entry.kind == .directory else { throw FilesystemError.notDirectory }
        return children[path] ?? []
    }

    public func open(_ path: String) async throws -> FileHandle {
        let node = try node(path)
        guard node.entry.kind != .directory else { throw FilesystemError.isDirectory }
        guard handles.count < limits.openHandles - pending,
              limits.fileBytes <= limits.snapshotBytes - chargedBytes, next < UInt64.max else {
            throw FilesystemError.limitExceeded
        }
        try Task.checkCancellation()
        next += 1
        let handle = FileHandle(owner: owner, sequence: next)
        pending += 1; chargedBytes += limits.fileBytes
        var reservation = limits.fileBytes
        defer { pending -= 1; chargedBytes -= reservation }
        let bytes: Data
        if node.entry.kind == .resource || node.entry.kind == .skill {
            guard let backend = node.backend, let key = node.entry.remoteKey else { throw FilesystemError.invalidCatalog }
            if node.entry.kind == .skill { bytes = try await backend.readSkill(uri: key) }
            else { bytes = try await backend.readResource(uri: key) }
        } else { bytes = node.metadata }
        try Task.checkCancellation(); try live()
        guard bytes.count <= limits.fileBytes else { throw FilesystemError.limitExceeded }
        // Force an owned value snapshot (including backends returning no-copy Data).
        let snapshot = bytes.withUnsafeBytes { Data($0) }
        handles[handle] = snapshot
        chargedBytes -= limits.fileBytes - snapshot.count
        reservation = 0
        return handle
    }

    public func read(_ handle: FileHandle, offset: Int, count: Int) throws -> Data {
        try live()
        guard let data = handles[handle] else { throw FilesystemError.invalidHandle }
        guard offset >= 0, count >= 0 else { throw FilesystemError.invalidRange }
        let start = min(offset, data.count), length = min(count, data.count - start)
        return data.subdata(in: start..<(start + length))
    }

    public func release(_ handle: FileHandle) throws {
        try live()
        guard let data = handles.removeValue(forKey: handle) else { throw FilesystemError.invalidHandle }
        chargedBytes -= data.count
    }

    /// Explicit dispatch only. A cancelled/lost response does not imply remote rollback.
    public func invoke(_ path: String, arguments: Data) async throws -> ToolOutput {
        let node = try node(path)
        guard node.entry.kind == .tool else { throw FilesystemError.notTool }
        guard node.invocationAllowed else { throw FilesystemError.denied }
        guard calls < limits.concurrentCalls, arguments.count <= limits.toolBytes else { throw FilesystemError.limitExceeded }
        guard let backend = node.backend, let key = node.entry.remoteKey else { throw FilesystemError.invalidCatalog }
        try Task.checkCancellation()
        let input = arguments.withUnsafeBytes { Data($0) }
        calls += 1; defer { calls -= 1 }
        let output = try await backend.callTool(name: key, arguments: input)
        try Task.checkCancellation(); try live()
        guard output.bytes.count <= limits.toolBytes else { throw FilesystemError.limitExceeded }
        return ToolOutput(bytes: output.bytes.withUnsafeBytes { Data($0) }, isError: output.isError)
    }

    /// Reject new work and retire handles. In-flight backend calls are not joined here.
    public func shutdown() {
        stopped = true
        for data in handles.values { chargedBytes -= data.count }
        handles.removeAll()
    }
}
