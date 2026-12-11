// SPDX-License-Identifier: Apache-2.0
import Foundation
import Glibc
import MCPFilesystem
import MCPFilesystemLinux

/// Local qualification fixture only. No network, external MCP server or secrets.
private actor Fixture: FilesystemBackend {
    private(set) var reads = 0, calls = 0
    func readResource(uri: String) async throws -> Data {
        guard uri == "foo://a/b" else { throw FilesystemError.notFound }
        reads += 1; return Data("hello from MCPFS\n".utf8)
    }
    func callTool(name: String, arguments: Data) async throws -> ToolOutput {
        guard name == "echo" else { throw FilesystemError.denied }
        calls += 1; return .init(bytes: arguments, isError: false, projection: .init(bytes: arguments, status: .json))
    }
}
@main struct Probe {
    static func main() async {
        do {
            let args = CommandLine.arguments
            guard args.count == 3, args[1] == "--fuse-fd", let fd = Int32(args[2]), fd >= 3 else { throw LinuxFailure(EINVAL) }
            let backend = Fixture()
            let mount = Mount(name: "fixture", backend: backend, items: [
                .init(kind: .resource, key: "foo://a/b"),
                .init(kind: .tool, key: "echo", metadata: Data("fixture echo".utf8))
            ], allowedTools: [Data("echo".utf8)])
            let vfs = try VirtualFilesystem(mounts: [mount], layout: .merged)
            let view = try await LinuxFilesystemView.create(vfs: vfs, uid: getuid(), gid: getgid())
            let receipt = try await FuseDescriptorDriver.serveOwned(fd, view: view, owner: getuid())
            print("FS02B_DESCRIPTOR_JOIN negotiated=\(receipt.negotiated) destroyed=\(receipt.destroyed) reads=\(await backend.reads) calls=\(await backend.calls)")
        } catch {
            Foundation.FileHandle.standardError.write(Data("FS02B_PROBE_ERROR \(error)\n".utf8)); exit(1)
        }
    }
}
