// SPDX-License-Identifier: Apache-2.0
/// Text whose identity is the exact sequence of its UTF-8 bytes.
///
/// Equality and hashing do not apply Unicode normalization. For example, a
/// precomposed character and its decomposed spelling remain distinct keys even
/// when Swift's ordinary `String` comparison considers them equivalent:
///
/// ```swift
/// let composed = ScalarText("\u{e9}")
/// let decomposed = ScalarText("e\u{301}")
/// precondition(composed != decomposed)
/// ```
///
/// This type stores text as a protocol identity value; it does not represent a
/// JSON value or impose a length limit.
public struct ScalarText: Sendable, Hashable, CustomStringConvertible {
    /// The stored text, without normalization or validation by this type.
    public let description: String
    /// Stores the supplied text without normalizing it or imposing a byte limit.
    ///
    /// - Parameter text: The text whose exact UTF-8 bytes define its identity.
    public init(_ text: String) { description = text }
    /// Compares the exact UTF-8 bytes of two identity values.
    ///
    /// - Parameters:
    ///   - lhs: The first identity value.
    ///   - rhs: The second identity value.
    /// - Returns: Whether their UTF-8 byte sequences are equal.
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.description.utf8.elementsEqual(rhs.description.utf8)
    }
    /// Feeds the UTF-8 byte count and bytes into a hasher, consistent with equality.
    ///
    /// - Parameter hasher: The hasher that receives this value's components.
    public func hash(into hasher: inout Hasher) {
        hasher.combine(description.utf8.count)
        for byte in description.utf8 { hasher.combine(byte) }
    }
}
