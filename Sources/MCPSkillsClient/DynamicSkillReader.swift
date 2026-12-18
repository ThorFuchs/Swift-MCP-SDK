// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPClient
import MCPSkillsFormat

/// One validated page of direct children. A listing is not a digest manifest.
public struct SkillDirectoryChild: Sendable {
    public let uri: String, name: String
    public let mimeType: String?
    public let raw: JSON
}
public struct SkillDirectoryPage: Sendable {
    public let directory: String, cursor: String?, nextCursor: String?
    public let children: [SkillDirectoryChild]
    public let raw: JSON
}

/// Capability- and origin-bound, completed directory observation. Its allowlist
/// cannot be extended by a subsequent resource response. No persisted approval.
public struct DynamicSkillReadAuthority: Sendable {
    public let entry: SkillEntry
    fileprivate let keys: Set<Data>
    public func permits(_ uri: String) -> Bool { keys.contains(Data(uri.utf8)) }
}
public struct LoadedDynamicSkill: Sendable {
    public let authority: DynamicSkillReadAuthority
    public let markdown: String
}

/// A single-use bounded traversal. The Client owns all protocol exchanges.
/// Exact byte identity, no URL normalization, no cross-root reads. This first
/// consumer profile intentionally rejects percent escapes and non-skill schemes.
public actor DynamicSkillDirectoryReader {
    private let client: Client, entry: SkillEntry
    private let root: Data
    private var pending: Set<Data>, seen: Set<Data>, files: Set<Data> = []
    private var active: Data?, cursor: String?, cursors: Set<Data> = []
    private var pages = 0, bytes = 0, busy = false, failed = false, sealed = false
    private let pageLimit: Int, byteLimit: Int

    fileprivate init(client: Client, entry: SkillEntry, maximumPages: Int, maximumBytes: Int) throws {
        guard entry.isDynamic, entry.origin == client.originIdentity,
              Self.valid(entry.uri), entry.uri.utf8.suffix(9).elementsEqual("/SKILL.md".utf8),
              (1...128).contains(maximumPages), (1...4_194_304).contains(maximumBytes) else {
            throw ClientError.invalidResponse("dynamic skill authority")
        }
        let root = Data(entry.uri.utf8.dropLast(9))
        guard root.count > 8, root.count <= maximumBytes else { throw ClientError.invalidResponse("dynamic skill root") }
        self.client = client; self.entry = entry; self.root = root
        pending = [root]; seen = [root]; bytes = root.count
        pageLimit = maximumPages; byteLimit = maximumBytes
    }

    private static func valid(_ uri: String) -> Bool {
        let b = uri.utf8
        guard b.count <= 3000, b.starts(with: "skill://".utf8),
              !b.contains(where: { $0 < 33 || [35,37,63,92,127].contains($0) }) else { return false }
        let pieces = b.dropFirst(8).split(separator: 47, omittingEmptySubsequences: false)
        return !pieces.isEmpty && pieces.allSatisfy { !$0.isEmpty && !$0.elementsEqual([46]) && !$0.elementsEqual([46,46]) }
    }
    private func charge(_ n: Int) throws {
        guard n >= 0, n <= byteLimit - bytes else { throw ClientError.invalidResponse("dynamic directory byte limit") }
        bytes += n
    }

    /// Calls resources/directory/read only for the next observed directory.
    /// A failed/cancelled page permanently retires the traversal. No retry.
    public func nextPage() async throws -> SkillDirectoryPage? {
        guard !busy, !failed, !sealed else { throw ClientError.invalidResponse("dynamic directory state") }
        guard let directory = active ?? pending.min(by: { $0.lexicographicallyPrecedes($1) }) else { return nil }
        busy = true
        defer { busy = false }
        do {
            try client.checkLifetime()
            guard pages < pageLimit else { throw ClientError.invalidResponse("dynamic directory page limit") }
            pages += 1
            let uri = String(decoding: directory, as: UTF8.self), inputCursor = cursor
            var params = [JSONMember("uri", value: .string(uri))]
            if let inputCursor { params.append(.init("cursor", value: .string(inputCursor))) }
            let raw = try await client.request("resources/directory/read", params: params)
            try client.checkLifetime()
            guard let object = raw.objectValue, object["resultType"]?.stringValue == "complete",
                  let values = object["resources"]?.arrayValue, values.count <= 1024 else {
                throw ClientError.invalidResponse("dynamic directory result")
            }
            // Some directory responses omit both hints; never infer cacheability.
            if object["ttlMs"] != nil || object["cacheScope"] != nil {
                guard let ttl = object["ttlMs"]?.numberValue, ttl.isInteger, !ttl.isNegative,
                      let scope = object["cacheScope"]?.stringValue, scope == "public" || scope == "private" else {
                    throw ClientError.invalidResponse("dynamic directory cache metadata")
                }
            }
            var prefix = directory; prefix.append(47)
            var children: [SkillDirectoryChild] = []
            for value in values {
                try client.checkLifetime()
                guard let child = value.objectValue, let uri = child["uri"]?.stringValue,
                      let name = child["name"]?.stringValue, !name.isEmpty, Self.valid(uri),
                      child["mimeType"] == nil || child["mimeType"]?.stringValue != nil else {
                    throw ClientError.invalidResponse("dynamic directory child")
                }
                let key = Data(uri.utf8), mime = child["mimeType"]?.stringValue
                guard key.starts(with: prefix), key.count > prefix.count, !key.dropFirst(prefix.count).contains(47),
                      seen.count < 1024, !seen.contains(key),
                      key.dropFirst(root.count).filter({ $0 == 47 }).count <= 32 else {
                    throw ClientError.invalidResponse("dynamic directory containment or identity")
                }
                for n in [key.count, name.utf8.count, mime?.utf8.count ?? 0] { try charge(n) }
                seen.insert(key)
                if mime?.utf8.elementsEqual("inode/directory".utf8) == true {
                    pending.insert(key)
                } else {
                    guard files.count < 512, key == Data(entry.uri.utf8) || !key.suffix(9).elementsEqual("/SKILL.md".utf8) else {
                        throw ClientError.invalidResponse("dynamic skill nested root or file limit")
                    }
                    files.insert(key)
                }
                children.append(.init(uri: uri, name: name, mimeType: mime, raw: value))
            }
            if let next = object["nextCursor"] {
                guard let value = next.stringValue, cursors.insert(Data(value.utf8)).inserted else {
                    throw ClientError.invalidResponse("dynamic directory cursor")
                }
                try charge(value.utf8.count); cursor = value; active = directory
            } else {
                pending.remove(directory); cursor = nil; active = nil; cursors.removeAll()
            }
            try client.checkLifetime()
            return .init(directory: uri, cursor: inputCursor, nextCursor: cursor, children: children, raw: raw)
        } catch { failed = true; throw error }
    }

    public func finish() throws -> DynamicSkillReadAuthority {
        try client.checkLifetime()
        guard !busy, !failed, !sealed, pending.isEmpty, active == nil, files.contains(Data(entry.uri.utf8)) else {
            throw ClientError.invalidResponse("incomplete dynamic directory")
        }
        sealed = true
        return .init(entry: entry, keys: files)
    }
}

extension SkillsClient {
    /// Explicit dynamic consent is carried by includeDynamic on list/get and
    /// this operation. Verify capability using this exact Client, not a caller's
    /// description from another origin. Fixed manifests never use this path.
    public func openDynamicDirectory(_ entry: SkillEntry, maximumPages: Int = 128,
                                     maximumBytes: Int = 4_194_304) async throws -> DynamicSkillDirectoryReader {
        try client.checkLifetime()
        guard entry.isDynamic, entry.origin == client.originIdentity else { throw ClientError.invalidResponse("dynamic skill origin") }
        let server = try await client.discover()
        guard server.capabilities["resources"] != nil,
              server.extensionSettings(Self.extensionIdentifier)?.objectValue?["directoryRead"]?.booleanValue == true else {
            throw ClientError.invalidResponse("dynamic directory capability")
        }
        return try DynamicSkillDirectoryReader(client: client, entry: entry, maximumPages: maximumPages, maximumBytes: maximumBytes)
    }

    private func dynamicBytes(_ uri: String, authority: DynamicSkillReadAuthority, maximumBytes: Int) async throws -> Data {
        try client.checkLifetime()
        guard authority.entry.isDynamic, authority.entry.origin == client.originIdentity,
              authority.permits(uri), (1...16_777_216).contains(maximumBytes) else {
            throw SkillVerificationError.notListed(uri: uri)
        }
        let result = try await client.readResourceResult(uri)
        try client.checkLifetime()
        guard result.contents.count == 1, let content = result.contents.first,
              content.uri.utf8.elementsEqual(uri.utf8) else { throw ClientError.invalidResponse("ambiguous dynamic skill contents") }
        let data: Data
        switch content {
        case .text(_, _, let text):
            guard text.utf8.count <= maximumBytes else { throw ClientError.invalidResponse("dynamic skill file limit") }
            data = Data(text.utf8)
        case .blob(_, _, let bytes):
            guard bytes.count <= maximumBytes else { throw ClientError.invalidResponse("dynamic skill file limit") }
            data = bytes
        }
        return data
    }

    /// Dynamic content is not digest-verified. Check every declared frontmatter
    /// field and the root name, every time the root is loaded; never cache/grant
    /// permission based on a prior dynamic observation.
    public func loadDynamic(_ authority: DynamicSkillReadAuthority, maximumBytes: Int = 1_048_576) async throws -> LoadedDynamicSkill {
        let entry = authority.entry
        let bytes = try await dynamicBytes(entry.uri, authority: authority, maximumBytes: maximumBytes)
        guard let markdown = String(validating: bytes, as: UTF8.self) else {
            throw SkillVerificationError.invalidFrontmatter(uri: entry.uri, reason: "not UTF-8")
        }
        let parsed: FrontmatterValue
        do { parsed = try Frontmatter.parse(markdown) }
        catch { throw SkillVerificationError.invalidFrontmatter(uri: entry.uri, reason: "parse failed") }
        if let field = Self.mismatch(parsed, entry.frontmatter) {
            throw SkillVerificationError.frontmatterMismatch(uri: entry.uri, field: field)
        }
        let parent = entry.uri.utf8.dropLast(9).split(separator: 47).last
        guard let name = entry.name, let parent, name.utf8.elementsEqual(parent), !name.isEmpty,
              entry.description?.isEmpty == false else {
            throw SkillVerificationError.frontmatterMismatch(uri: entry.uri, field: "name/description")
        }
        try client.checkLifetime()
        return .init(authority: authority, markdown: markdown)
    }

    /// Revalidate the root before reading any supporting file. An old loaded
    /// value is not a durable authorization for arbitrary later dynamic bytes.
    public func dynamicFile(_ uri: String, of authority: DynamicSkillReadAuthority,
                            maximumBytes: Int = 1_048_576) async throws -> Data {
        guard authority.permits(uri) else { throw SkillVerificationError.notListed(uri: uri) }
        let loaded = try await loadDynamic(authority, maximumBytes: maximumBytes)
        if uri.utf8.elementsEqual(authority.entry.uri.utf8) { return Data(loaded.markdown.utf8) }
        return try await dynamicBytes(uri, authority: authority, maximumBytes: maximumBytes)
    }
}
