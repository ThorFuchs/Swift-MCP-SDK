// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON

/// Parses and writes JSON wire values using the caller-supplied finite limits.
public enum WireCodec {
    /// Parses UTF-8 JSON bytes and returns the value with the parser work report.
    ///
    /// - Parameters:
    ///   - bytes: The JSON bytes to parse.
    ///   - limits: The limits passed to the JSON parser.
    /// - Returns: The parsed JSON value and reported statistics.
    /// - Throws: An error propagated by the JSON parser, including invalid input or exceeded limits.
    public static func parse(_ bytes: [UInt8], limits: JSONLimits) throws -> JSONOperationReport<JSON> {
        try JSONParser(options: .init(limits: limits)).parseWithReport(bytes)
    }
    /// Writes a JSON value using the preserved number style.
    ///
    /// - Parameters:
    ///   - value: The JSON value to encode.
    ///   - limits: The limits passed to the JSON writer.
    /// - Returns: Encoded bytes and the writer work report.
    /// - Throws: An error propagated by the JSON writer, including exceeded limits.
    public static func write(_ value: JSON, limits: JSONLimits) throws -> JSONOperationReport<Data> {
        try JSONWriter(options: .init(limits: limits, numberStyle: .preserved)).writeWithReport(value)
    }
}
