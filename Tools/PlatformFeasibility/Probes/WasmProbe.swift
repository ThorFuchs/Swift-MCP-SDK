// SPDX-License-Identifier: Apache-2.0
import Foundation
import MCPProtocol

@main struct WasmProbe {
    static func main() throws {
        if CommandLine.arguments.dropFirst().first == "missing-resources" {
            // A trap or a successful read without the explicitly granted resources is RED.
            try rejects("missing_resources") {
                _ = try FrozenWireSchema.read(maximumBytes: FrozenWireSchema.byteCount)
            }
            return
        }
        try wireWitnesses()
        print("WIRE_PROBE_PASS cases=9")
    }
}
