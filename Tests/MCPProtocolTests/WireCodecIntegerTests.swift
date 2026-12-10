// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import JSON
import MCPProtocol

@Test(arguments: [Int64.min, -60000, -1, 0, 1, 60000, Int64.max])
func wireCodecWritesConstructedSignedIntegerWithoutExponent(_ integer: Int64) throws {
    let value = JSON.number(JSONNumber(integer: integer))
    let bytes = try WireCodec.write(value, limits: .balanced).result
    #expect(String(decoding: bytes, as: UTF8.self) == String(integer))
    let reparsed = try WireCodec.parse(Array(bytes), limits: .balanced).result
    #expect(try JSONComparison.equals(value, reparsed, limits: .balanced))
}

@Test func wireCodecWritesConstructedUnsignedIntegerWithoutExponent() throws {
    let value = JSON.number(JSONNumber(integer: UInt64.max))
    let bytes = try WireCodec.write(value, limits: .balanced).result
    #expect(String(decoding: bytes, as: UTF8.self) == String(UInt64.max))
}

@Test(arguments: ["6e4", "1.00", "-0", "1.250e+03", "60000"])
func wireCodecPreservesParsedNumberSpelling(_ spelling: String) throws {
    let parsed = try WireCodec.parse(Array(spelling.utf8), limits: .balanced).result
    let bytes = try WireCodec.write(parsed, limits: .balanced).result
    #expect(String(decoding: bytes, as: UTF8.self) == spelling)
}
