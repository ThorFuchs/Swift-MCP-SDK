// SPDX-License-Identifier: Apache-2.0
import Foundation
import HummingbirdCore

/// Consume raw bytes without repairing UTF-8 or collecting an unbounded String.
enum HTTPRequestReader {
    static func collect(_ body: RequestBody, maximumBytes: Int) async throws -> Data {
        var data = Data()
        for try await buffer in body {
            try Task.checkCancellation()
            guard buffer.readableBytes <= maximumBytes - data.count else { throw HTTPAdmission.Failure.tooLarge }
            data.append(contentsOf: buffer.readableBytesView)
        }
        return data
    }
}
