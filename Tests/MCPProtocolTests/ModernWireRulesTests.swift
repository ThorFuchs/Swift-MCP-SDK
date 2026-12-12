// SPDX-License-Identifier: Apache-2.0
import Foundation
import JSON
import MCPProtocol
import Testing

private func plan(_ name: FrozenWireDefinition) throws -> WireDefinitionPlan {
    let document = try FrozenWireSchema.parse(FrozenWireSchema.read(maximumBytes: 262_144), limits: .balanced).result
    return try WireDefinitionPlan.compile(document.root(at: name, limits: .balanced).result, limits: .balanced).result
}

@Test func datedResultRequirementsBeyondGeneratedSchema() throws {
    let input = try plan(.InputRequiredResult)
    #expect(try input.validate(JSONParser().parse(#"{"resultType":"input_required","requestState":"x"}"#), limits: .balanced).result)
    #expect(try !input.validate(JSONParser().parse(#"{"resultType":"input_required"}"#), limits: .balanced).result)
    #expect(try !input.validate(JSONParser().parse(#"{"resultType":"complete","requestState":"x"}"#), limits: .balanced).result)
    let call = try plan(.CallToolResultResponse)
    #expect(try !call.validate(JSONParser().parse(#"{"jsonrpc":"2.0","id":1,"result":{"resultType":"input_required"}}"#), limits: .balanced).result)
    let completion = try plan(.CompleteResult)
    let invalid = "{\"resultType\":\"complete\",\"completion\":{\"values\":[" + Array(repeating: "\"x\"", count: 101).joined(separator: ",") + "]}}"
    #expect(try !completion.validate(JSONParser().parse(invalid), limits: .balanced).result)
}

@Test func modernErrorPayloadsHaveFrozenCodesAndData() throws {
    let unsupported = try ErrorEnvelope.make(.unsupportedVersion(requested: ScalarText("unsupported")), id: RequestID(.string("id")), limits: .balanced).result
    #expect(try plan(.UnsupportedProtocolVersionError).validate(unsupported, limits: .balanced).result)
    let capsPlan = try plan(.ClientCapabilities)
    let caps = try #require(capsPlan.project(JSONParser().parse(#"{"sampling":{}}"#), as: MCPWire.ClientCapabilities.self, limits: .balanced).result)
    let missing = try ErrorEnvelope.make(.missingCapability(required: caps), id: RequestID(.string("id")), limits: .balanced).result
    #expect(try plan(.MissingRequiredClientCapabilityError).validate(missing, limits: .balanced).result)
    let unknown = try ErrorEnvelope.make(code: .invalidRequest, id: nil, limits: .balanced).result
    #expect(unknown.objectValue?["id"] == .null)
    #expect(throws: WireFailure.invalidParams) { try ErrorEnvelope.make(code: .missingCapability, id: nil, limits: .balanced) }
}

@Test func metadataNamesAndMandatoryExtensionPrefixesFollowDatedAuthority() throws {
    let meta = try plan(.MetaObject)
    #expect(try meta.validate(JSONParser().parse(#"{"com.example/details":{"é":1,"e\u0301":2},"traceparent":"00-0af7651916cd43dd8448eb211c80319c-00f067aa0ba902b7-01"}"#), limits: .balanced).result)
    for invalid in [#"{"é":1}"#, #"{"com..example/key":1}"#, #"{"bad_":1}"#, #"{"good\n":1}"#] {
        #expect(try !meta.validate(JSONParser().parse(invalid), limits: .balanced).result)
    }
    let caps = try plan(.ClientCapabilities)
    #expect(try caps.validate(JSONParser().parse(#"{"extensions":{"com.example/feature":{}}}"#), limits: .balanced).result)
    #expect(try !caps.validate(JSONParser().parse(#"{"extensions":{"unprefixed":{}}}"#), limits: .balanced).result)
}


@Suite struct RequestIDConstructionBoundaryCases {
    @Test func uncheckedFractionalCaseCannotBecomeAnErrorResponseID() throws {
        let raw = try JSONParser().parse("1.5")
        let number = try #require(raw.numberValue)
        #expect(throws: WireFailure.invalidRequest) { _ = try RequestID(raw) }
        let direct = RequestID.integer(number)
        // The raw enum projection is deliberately not a throwing initializer.
        #expect(direct.value == raw)
        #expect(throws: WireFailure.invalidRequest) {
            _ = try ErrorEnvelope.make(code: .invalidRequest, id: direct, limits: .balanced)
        }
        let capsPlan = try plan(.ClientCapabilities)
        let caps = try #require(capsPlan.project(JSONParser().parse("{}"),
            as: MCPWire.ClientCapabilities.self, limits: .balanced).result)
        let errors: [ModernProtocolError] = [
            .standard(.invalidRequest), .resourceNotFound(uri: ScalarText("file:///missing")),
            .unsupportedVersion(requested: ScalarText("unknown")), .missingCapability(required: caps)
        ]
        for error in errors {
            #expect(throws: WireFailure.invalidRequest) {
                _ = try ErrorEnvelope.make(error, id: direct, limits: .balanced)
            }
        }
    }

    @Test func mathematicalIntegerAndCallerAdmittedStringStayExact() throws {
        let integer = try JSONParser().parse("9007199254740993.0")
        let id = try RequestID(integer)
        let value = try ErrorEnvelope.make(code: .invalidRequest, id: id, limits: .balanced).result
        #expect(value.objectValue?["id"] == integer)
        let text = String(repeating: "x", count: 4097)
        #expect(throws: WireFailure.limit) { _ = try RequestID(.string(text)) }
        let explicitlyAdmitted = try RequestID(.string(text), maximumUTF8Bytes: 4097)
        let extended = try ErrorEnvelope.make(code: .invalidRequest, id: explicitlyAdmitted, limits: .balanced).result
        #expect(extended.objectValue?["id"] == .string(text))
        let unknown = try ErrorEnvelope.make(code: .invalidRequest, id: nil, limits: .balanced).result
        #expect(unknown.objectValue?["id"] == .null)
    }
}


@Suite struct JSONValueAuthorityCases {
    @Test func recursiveJSONValueAdmitsAllRepresentableKindsWithoutRounding() throws {
        let valuePlan = try plan(.JSONValue)
        for text in ["null", "true", "false", "0", "1.25", "-0.00001", "9007199254740993.125",
                     #""text""#, "[]", "{}", #"[null,1.25,{"é":-0.125,"e\u0301":[null,9007199254740993.125]}]"#] {
            let raw = try JSONParser().parse(text)
            let value = try #require(valuePlan.project(raw, as: MCPWire.JSONValue.self, limits: .balanced).result)
            #expect(value.value == raw)
            #expect(try JSONParser().parse(value.write(limits: .balanced).result) == raw)
        }
    }

    @Test func objectArrayAndCapabilitySettingsRetainTheirOwnShape() throws {
        let object = try plan(.JSONObject), array = try plan(.JSONArray)
        #expect(try object.validate(JSONParser().parse(#"{"null":null,"numbers":[0.125,{"nested":null}]}"#), limits: .balanced).result)
        #expect(try array.validate(JSONParser().parse(#"[null,0.125,{"nested":null}]"#), limits: .balanced).result)
        for value in ["null", "0.125"] {
            #expect(try !object.validate(JSONParser().parse(value), limits: .balanced).result)
            #expect(try !array.validate(JSONParser().parse(value), limits: .balanced).result)
        }
        let good = try JSONParser().parse(#"{"extensions":{"com.example/feature":{"nullable":null,"ratio":0.125,"nested":[null,1.5]}}}"#)
        let bad = try JSONParser().parse(#"{"extensions":{"com.example/feature":null}}"#)
        let unprefixed = try JSONParser().parse(#"{"extensions":{"unprefixed":{"n":null}}}"#)
        for kind in [FrozenWireDefinition.ClientCapabilities, .ServerCapabilities] {
            let caps = try plan(kind)
            #expect(try caps.validate(good, limits: .balanced).result)
            #expect(try !caps.validate(bad, limits: .balanced).result)
            #expect(try !caps.validate(unprefixed, limits: .balanced).result)
        }
    }

    @Test func integerFieldsAndSamplingEnvelopeStayStrict() throws {
        let sampling = try plan(.CreateMessageRequestParams)
        #expect(try sampling.validate(JSONParser().parse(#"{"messages":[],"maxTokens":8,"metadata":{"nested":[null,1.25]}}"#), limits: .balanced).result)
        #expect(try !sampling.validate(JSONParser().parse(#"{"messages":[],"maxTokens":8.5,"metadata":{"n":null}}"#), limits: .balanced).result)
        #expect(try !sampling.validate(JSONParser().parse(#"{"messages":[],"maxTokens":8,"metadata":null}"#), limits: .balanced).result)
        for kind in [FrozenWireDefinition.RequestId, .ProgressToken] {
            let strict = try plan(kind)
            for raw in ["null", "1.25", "true"] {
                #expect(try !strict.validate(JSONParser().parse(raw), limits: .balanced).result)
            }
            #expect(try strict.validate(JSONParser().parse("9007199254740993.0"), limits: .balanced).result)
        }
        let ttl = try plan(.CacheableResult)
        for raw in [#"{"cacheScope":"private","resultType":"complete","ttlMs":1.25}"#,
                    #"{"cacheScope":"private","resultType":"complete","ttlMs":-1}"#] {
            #expect(try !ttl.validate(JSONParser().parse(raw), limits: .balanced).result)
        }
        #expect(try !plan(.Error).validate(JSONParser().parse(#"{"code":-32602.5,"message":"invalid"}"#), limits: .balanced).result)
    }

    @Test func sharedRequestIDKindCheckPreservesExactAdmittedValues() throws {
        let fractional = try #require(JSONParser().parse("1.25").numberValue)
        #expect(throws: WireFailure.invalidRequest) { try RequestID.integer(fractional).requireWireKind() }
        let raw = try JSONParser().parse("9007199254740993.0")
        let integer = try RequestID(raw)
        try integer.requireWireKind()
        #expect(integer.value == raw)
        let text = String(repeating: "x", count: 4097)
        let custom = try RequestID(.string(text), maximumUTF8Bytes: 4097)
        try custom.requireWireKind()
        #expect(custom.value == .string(text))
    }
}
