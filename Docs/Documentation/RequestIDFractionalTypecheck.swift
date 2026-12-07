import JSON
import MCPProtocol
let fractional = try JSONNumber(parsing: "1.5")
let identifier = RequestID.integer(fractional)
let serialized = identifier.value
