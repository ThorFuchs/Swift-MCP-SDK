// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol

enum ProbeFailure: Error { case assertion(String) }
func require(_ condition: Bool, _ name: String) throws {
    guard condition else { throw ProbeFailure.assertion(name) }
}
func pass(_ name: String) { print("CASE \(name) PASS") }
func rejects(_ name: String, _ operation: () throws -> Void) throws {
    do { try operation() }
    catch { pass(name); return }
    throw ProbeFailure.assertion(name)
}

func wireWitnesses() throws {
    let limits = JSONLimits.balanced
    let integer = try WireCodec.parse(Array("9007199254740993".utf8), limits: limits).result
    let id = try RequestID(integer)
    let written = try WireCodec.write(id.value, limits: limits).result
    try require(String(decoding: written, as: UTF8.self) == "9007199254740993", "exact_integer")
    pass("exact_integer")
    try require(ScalarText("\u{e9}") != ScalarText("e\u{301}") &&
                Set([ScalarText("\u{e9}"), ScalarText("e\u{301}")]).count == 2, "scalar_identity")
    pass("scalar_identity")
    do {
        _ = try RequestID(.null)
        throw ProbeFailure.assertion("accepted null id")
    } catch WireFailure.invalidRequest { }
    let fraction = try WireCodec.parse(Array("1.5".utf8), limits: limits).result
    do {
        _ = try RequestID(fraction)
        throw ProbeFailure.assertion("accepted fractional id")
    } catch WireFailure.invalidRequest { }
    pass("invalid_id")
    let header = HeaderDeclaration(path: [ScalarText("e\u{301}")], name: "Mcp-Param-Probe", primitive: .integer)
    try require(header.path == [ScalarText("e\u{301}")] && header.path != [ScalarText("\u{e9}")] &&
                header.primitive.rawValue == "integer" && WireMethod.callTool.mirroredNameField == "name",
                "header_declaration")
    pass("header_declaration")
    let bytes = try FrozenWireSchema.read(maximumBytes: FrozenWireSchema.byteCount)
    try require(bytes.count == 181_474 && FrozenWireSchema.sha256 ==
                "ef70b61f99b6d2e5e3b46863822eab08dff6a45bedc7a08914e0e5b133f40203", "frozen_resource")
    let document = try FrozenWireSchema.parse(bytes, limits: limits).result
    pass("frozen_resource")
    var corrupted = bytes
    corrupted[corrupted.startIndex] ^= 1
    do {
        _ = try FrozenWireSchema.parse(corrupted, limits: limits)
        throw ProbeFailure.assertion("accepted corrupt schema")
    } catch WireFailure.invalidRequest { }
    pass("corrupt_schema")
    let root = try document.root(at: .TextContent, limits: limits).result
    let plan = try WireDefinitionPlan.compile(root, limits: limits).result
    let positive = try JSONParser().parse(#"{"type":"text","text":"hello"}"#)
    let negative = try JSONParser().parse(#"{"type":"text","text":7}"#)
    try require(try plan.validate(positive, limits: limits).result, "schema_positive")
    pass("schema_positive")
    try require(try !plan.validate(negative, limits: limits).result, "schema_negative")
    pass("schema_negative")
    var tiny = limits
    tiny[.workUnits] = 1
    try rejects("budget_failure") { _ = try plan.validate(positive, limits: tiny) }
}
