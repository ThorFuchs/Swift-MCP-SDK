import JSON
import MCPProtocol

let composed = ScalarText("\u{e9}")
let decomposed = ScalarText("e\u{301}")
precondition(composed != decomposed)

let textID = try RequestID(.string("request-1"), maximumUTF8Bytes: 64)
let integerID = try RequestID(.number(JSONNumber(integer: Int64(9_007_199_254_740_993))))
let textValue: JSON = textID.value
let integerValue: JSON = integerID.value
_ = (textValue, integerValue)
