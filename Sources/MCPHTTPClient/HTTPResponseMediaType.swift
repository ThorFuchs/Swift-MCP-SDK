// SPDX-License-Identifier: Apache-2.0

/// Media-type admission at the transport boundary. Only one Content-Type is
/// permitted; type/subtype matching is exact and ASCII case-insensitive. A
/// syntactically valid parameter never changes the selected representation.
enum HTTPResponseMediaType: String, Sendable {
    case json = "application/json"
    case eventStream = "text/event-stream"

    static func classify(_ values: [String]) -> Self? {
        guard values.count == 1, let value = values.first else { return nil }
        let bytes = Array(value.utf8)
        var cursor = 0
        func tokenByte(_ b: UInt8) -> Bool {
            (48...57).contains(b) || (65...90).contains(b) || (97...122).contains(b) ||
                [33, 35, 36, 37, 38, 39, 42, 43, 45, 46, 94, 95, 96, 124, 126].contains(b)
        }
        func ows() {
            while cursor < bytes.count && (bytes[cursor] == 32 || bytes[cursor] == 9) { cursor += 1 }
        }
        func token() -> Range<Int>? {
            let start = cursor
            while cursor < bytes.count && tokenByte(bytes[cursor]) { cursor += 1 }
            return start < cursor ? start..<cursor : nil
        }
        func quoted() -> Bool {
            cursor += 1 // opening quote
            while cursor < bytes.count {
                let b = bytes[cursor]; cursor += 1
                if b == 34 { return true }
                if b == 92 {
                    guard cursor < bytes.count else { return false }
                    let escaped = bytes[cursor]; cursor += 1
                    guard escaped == 9 || (32...126).contains(escaped) || escaped >= 128 else { return false }
                } else {
                    guard b == 9 || b == 32 || b == 33 || (35...91).contains(b) ||
                        (93...126).contains(b) || b >= 128 else { return false }
                }
            }
            return false
        }
        ows()
        guard let type = token(), cursor < bytes.count, bytes[cursor] == 47 else { return nil }
        cursor += 1
        guard let subtype = token() else { return nil }
        let media = String(decoding: bytes[type.lowerBound..<subtype.upperBound], as: UTF8.self).lowercased()
        guard let result = Self(rawValue: media) else { return nil }
        ows()
        while cursor < bytes.count {
            guard bytes[cursor] == 59 else { return nil }
            cursor += 1; ows()
            // HTTP's parameters grammar allows an empty parameter slot.
            if cursor == bytes.count || bytes[cursor] == 59 { continue }
            guard token() != nil, cursor < bytes.count, bytes[cursor] == 61 else { return nil }
            cursor += 1
            guard cursor < bytes.count else { return nil }
            if bytes[cursor] == 34 {
                guard quoted() else { return nil }
            } else {
                guard token() != nil else { return nil }
            }
            ows()
        }
        return result
    }
}
