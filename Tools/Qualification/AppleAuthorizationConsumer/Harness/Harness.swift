// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization

@main struct Harness {
    static func main() async throws {
        var count = 0
        func check(_ condition: Bool) { precondition(condition); count += 1 }
        let target = CallbackTarget(URL(string:"com.example.app://oauth/return")!)!
        for (text,expected) in [("com.example.app://oauth/return?code=synthetic",true),
            ("com.example.app://other/return?code=x",false), ("com.example.app://oauth/return#fragment",false),
            ("com.example.app://oauth/%72eturn?code=x",false), ("com.other.app://oauth/return",false),
            ("com.example.app://user@oauth/return",false), ("com.example.app://oauth:44/return",false)] {
            check(target.accepts(URL(string:text)!) == expected)
        }
        for text in ["https://example.invalid/return", "com.example.app://oauth/return?fixed=1", "com.example.app://oauth/return#x", "com.example.app://user@oauth/return"] {
            check(CallbackTarget(URL(string:text)!) == nil)
        }
        for _ in 0..<32 {
            let gate = BrowserGate()
            check(gate.resolve(.startFailed)); check(!gate.resolve(.platformFailure))
            check(await gate.wait(timeout:.seconds(1)) == .startFailed)
            let timed = BrowserGate(); check(await timed.wait(timeout:.zero) == .timedOut); check(!timed.resolve(.cancelled))
            let cancelled = BrowserGate(); let task = Task { await cancelled.wait(timeout:.seconds(10)) }
            task.cancel(); check(await task.value == .cancelled); check(!cancelled.resolve(.platformFailure))
            let racing = BrowserGate()
            let winners = await withTaskGroup(of: Bool.self, returning: Int.self) { group in
                for _ in 0..<16 { group.addTask { racing.resolve(.rejected) } }
                var result = 0; for await won in group { if won { result += 1 } }; return result
            }
            check(winners == 1); check(await racing.wait(timeout:.seconds(1)) == .rejected)
        }
        let endpoint = try AuthorizationRecord.endpointKey(URL(string:"https://example.invalid/mcp/a")!)
        let record = AuthorizationRecord(endpoint:endpoint,issuer:"https://issuer.invalid",resource:"https://example.invalid/mcp/a",
            clientID:"fixture",clientSecret:"synthetic",authentication:"client_secret_basic",accessToken:"synthetic-access",refreshToken:"synthetic-refresh",scopes:["read"],expiresAt:Date(timeIntervalSince1970:1000))
        let encoded = try record.encode(endpoint:endpoint)
        check(try AuthorizationRecord.decode(encoded,endpoint:endpoint) == record)
        func fails(_ f: () throws -> Void, _ expected: RecordFailure) {
            do { try f(); preconditionFailure("accepted invalid record") }
            catch { check(error as? RecordFailure == expected) }
        }
        fails({ _ = try AuthorizationRecord.decode(encoded,endpoint:endpoint+"b") },.invalidRecord)
        fails({ _ = try AuthorizationRecord.decode(Data([0]),endpoint:endpoint) },.invalidRecord)
        fails({ _ = try AuthorizationRecord.decode(Data(repeating:0,count:AuthorizationRecord.maximumBytes+1),endpoint:endpoint) },.tooLarge)
        var wrong = record; wrong.version = 2
        fails({ _ = try wrong.encode(endpoint:endpoint) },.invalidRecord)
        for name in ["", "other space", "é", String(repeating:"a",count:129)] { fails({ try AuthorizationRecord.validateNamespace(name) },.invalidNamespace) }
        try AuthorizationRecord.validateNamespace("org.example.probe-1"); count += 1
        for url in ["http://example.invalid", "https://user@example.invalid", "https://example.invalid/#f"] { fails({ _ = try AuthorizationRecord.endpointKey(URL(string:url)!) },.invalidEndpoint) }
        print("IC06_ISOLATED_CONTROLS=\(count) PASS")
    }
}
