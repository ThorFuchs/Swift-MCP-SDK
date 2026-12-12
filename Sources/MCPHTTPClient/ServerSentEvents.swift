// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Incremental text/event-stream parser. One partial line, one partial event,
/// and at most one emitted event at a time; the consumer owns backpressure.
/// Comments, event, id and retry fields are ignored. Preserve CR/LF and EOF
/// behavior of the original parser.
struct ServerSentEvents {
    let maximumBytes: Int
    private var line: [UInt8] = []
    private var data: [UInt8] = []
    private var hasData = false
    private var lastWasCR = false

    init(maximumBytes: Int) { self.maximumBytes = maximumBytes }

    /// The caller still owns the input chunk. Do not copy it or buffer a batch
    /// of completed events. Check cancellation while parsing long partial lines
    /// and around each awaited receiver invocation.
    mutating func deliver<Bytes: Sequence>(_ bytes: Bytes,
        receive: @Sendable (Data) async throws -> Void) async throws where Bytes.Element == UInt8 {
        try Task.checkCancellation()
        var sinceCheckpoint = 0
        for byte in bytes {
            if sinceCheckpoint == 1024 {
                try Task.checkCancellation()
                sinceCheckpoint = 0
            }
            sinceCheckpoint += 1
            if let event = try consume(byte) {
                try Task.checkCancellation()
                try await receive(event)
                try Task.checkCancellation()
            }
        }
        try Task.checkCancellation()
    }

    /// One byte produces at most one complete event.
    mutating func consume(_ byte: UInt8) throws -> Data? {
        guard maximumBytes > 0 else { throw HTTPClientTransportError.messageTooLarge }
        if byte == 0x0A, lastWasCR { lastWasCR = false; return nil }
        lastWasCR = byte == 0x0D
        if byte == 0x0A || byte == 0x0D {
            return try endLine()
        }
        guard line.count < maximumBytes else { throw HTTPClientTransportError.messageTooLarge }
        line.append(byte)
        return nil
    }

    mutating func finishEvent() throws -> Data? {
        try Task.checkCancellation()
        guard maximumBytes > 0 else { throw HTTPClientTransportError.messageTooLarge }
        if !line.isEmpty, let event = try endLine() { return event }
        return takeEvent()
    }

    private mutating func takeEvent() -> Data? {
        guard hasData else { return nil }
        let event = Data(data)
        data = []; hasData = false
        return event
    }

    private mutating func endLine() throws -> Data? {
        defer { line = [] }
        if line.isEmpty { return takeEvent() }
        if line.first == UInt8(ascii: ":") { return nil }
        let colon = line.firstIndex(of: UInt8(ascii: ":")) ?? line.endIndex
        guard line[..<colon].elementsEqual("data".utf8) else { return nil }
        var value = line[min(colon + 1, line.endIndex)...]
        if value.first == UInt8(ascii: " ") { value = value.dropFirst() }
        let separator = hasData ? 1 : 0
        // Admit the complete addition, including the line separator, before
        // appending anything. Subtraction avoids overflow on size arithmetic.
        guard data.count <= maximumBytes,
              separator <= maximumBytes - data.count,
              value.count <= maximumBytes - data.count - separator else {
            throw HTTPClientTransportError.messageTooLarge
        }
        if hasData { data.append(0x0A) }
        data.append(contentsOf: value); hasData = true
        return nil
    }
}
