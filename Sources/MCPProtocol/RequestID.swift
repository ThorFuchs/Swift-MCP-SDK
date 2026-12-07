// SPDX-License-Identifier: Apache-2.0
import JSON

/// An MCP request identifier stored as scalar-exact text or a JSON number.
///
/// ``init(_:maximumUTF8Bytes:)`` accepts a bounded JSON string or a
/// mathematically integral JSON number, without converting the number through a
/// machine integer or `Double`. Direct construction with ``string(_:)`` or
/// ``integer(_:)`` bypasses that initializer's checks. Callers constructing a
/// case directly must enforce the relevant string limit or integer invariant
/// before using the value where a valid request identifier is required.
public enum RequestID: Sendable {
    case string(ScalarText), integer(JSONNumber)
    /// Validates and stores a JSON string or mathematically integral number.
    ///
    /// The byte limit applies to a string's UTF-8 representation. Numeric values
    /// retain their `JSONNumber` value and are not subject to that string
    /// limit, although the limit must still be positive.
    ///
    /// - Parameters:
    ///   - value: A JSON string or mathematically integral JSON number.
    ///   - maximumUTF8Bytes: The positive maximum UTF-8 byte count for a string.
    /// - Throws: `WireFailure.invalidLimit` if the limit is not positive;
    ///   `WireFailure.limit` if a string exceeds it; or
    ///   `WireFailure.invalidRequest` for any other value or a fractional number.
    public init(_ value: JSON, maximumUTF8Bytes: Int = 4096) throws {
        guard maximumUTF8Bytes > 0 else { throw WireFailure.invalidLimit }
        switch value {
        case .string(let text):
            guard text.utf8.count <= maximumUTF8Bytes else { throw WireFailure.limit }
            self = .string(ScalarText(text))
        case .number(let number) where number.isInteger: self = .integer(number)
        default: throw WireFailure.invalidRequest
        }
    }
    /// The stored string or number projected as JSON without revalidation.
    public var value: JSON {
        switch self { case .string(let text): .string(text.description); case .integer(let number): .number(number) }
    }
}
