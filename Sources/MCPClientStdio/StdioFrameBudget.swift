// SPDX-License-Identifier: Apache-2.0

/// Logical frame/payload ownership. Mutated only under the transport state mutex.
/// A reservation is an inclusive, atomic count-and-byte admission. Neither
/// capacity is a claim about allocator overhead or subprocess/kernel buffers.
struct StdioFrameBudget: Sendable, Equatable {
    let maximumFrames: Int
    let maximumBytes: Int
    private(set) var frames = 0
    private(set) var bytes = 0

    init(maximumFrames: Int = 512, maximumBytes: Int = 33_554_432) {
        precondition((1...512).contains(maximumFrames))
        precondition((1...33_554_432).contains(maximumBytes))
        self.maximumFrames = maximumFrames
        self.maximumBytes = maximumBytes
    }

    mutating func reserve(frames count: Int, bytes size: Int) -> Bool {
        guard count > 0, size >= 0,
              count <= maximumFrames - frames, size <= maximumBytes - bytes else { return false }
        frames += count
        bytes += size
        return true
    }

    mutating func release(frames count: Int, bytes size: Int) {
        precondition(count >= 0 && count <= frames && size >= 0 && size <= bytes)
        frames -= count
        bytes -= size
    }

    // Only the joined run owner may abandon outstanding writer ownership.
    mutating func reset() { frames = 0; bytes = 0 }
}
