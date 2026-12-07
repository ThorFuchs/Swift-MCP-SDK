// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPTasks
@testable import MCPInProcess

private func taskWireJSON(_ text: String) throws -> JSON {
    try JSONParser().parseWithReport(Array(text.utf8)).result
}
private let taskAlice = VerifiedPrincipal(subject:ScalarText("tasks-alice"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
private let taskBob = VerifiedPrincipal(subject:ScalarText("tasks-bob"),issuer:ScalarText("host"),resource:ScalarText("local"),scopes:[])
private func taskRequest(_ method: String, id: Int, fields: String) -> OutgoingRequest {
    let body = Data("{\"jsonrpc\":\"2.0\",\"id\":\(id),\"method\":\"\(method)\",\"params\":{\"_meta\":{\"io.modelcontextprotocol/protocolVersion\":\"2026-07-28\",\"io.modelcontextprotocol/clientCapabilities\":{\"extensions\":{\"io.modelcontextprotocol/tasks\":{}}}}\(fields)}}".utf8)
    return OutgoingRequest(id:.integer(JSONNumber(integer:id)),method:method,name:nil,body:body)
}
private final class TaskStreamFrames: Sendable {
    private let storage = Mutex<[JSON]>([])
    func append(_ bytes: Data) throws { let value = try JSONParser().parseWithReport(Array(bytes)).result; storage.withLock { $0.append(value) } }
    var values: [JSON] { storage.withLock { $0 } }
    func events(_ method: String) -> [JSONObject] { values.compactMap { $0.objectValue?["method"]?.stringValue == method ? $0.objectValue?["params"]?.objectValue : nil } }
    func task(_ id: String) -> [JSONObject] { events("notifications/tasks").filter { $0["taskId"]?.stringValue == id } }
}
private func waitTaskCondition(_ condition: @escaping @Sendable () -> Bool) async throws {
    let end = ContinuousClock.now.advanced(by:.seconds(15))
    while !condition() { guard ContinuousClock.now < end else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
}

@Suite(.serialized) struct TaskNotificationsIntegrationTests {
    @Test func taskStatusUsesListenStreamWithScopedGracefulOwnership() async throws {
        let runtime = TaskRuntime(), allowSuccess = Mutex(false), allowFailure = Mutex(false)
        let success = runtime.tool(definition:try taskWireJSON(#"{"name":"slow_success","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowSuccess.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            return try taskWireJSON(#"{"resultType":"complete","content":[{"type":"text","text":"done"}]}"#)
        }
        let failure = runtime.tool(definition:try taskWireJSON(#"{"name":"slow_failure","inputSchema":{"type":"object"}}"#)) { _,_ in
            while !allowFailure.withLock({ $0 }) { try await Task.sleep(for:.milliseconds(5)) }
            throw TaskFailure(code:-32603,message:"expected task failure")
        }
        let server = try await Server.make(info:taskWireJSON(#"{"name":"task-stream-test","version":"1"}"#),
            catalog:ServerCatalog(tools:[success,failure],extensions:[runtime.registration()]),
            cursors:CursorProtector(keys:[.init(identifier:ScalarText("test"),material:Data(repeating:1,count:32))],active:ScalarText("test"),clock:{1000}))
        let first = try InProcessSession(server:server,principal:taskAlice), second = try InProcessSession(server:server,principal:taskAlice)
        let foreign = try InProcessSession(server:server,principal:taskBob)
        let running = Task { try await runtime.run() }
        var listeners: [Task<Void,any Error>] = []
        defer { allowSuccess.withLock { $0 = true }; allowFailure.withLock { $0 = true } }
        do {
            let deadline = ContinuousClock.now.advanced(by:.seconds(15))
            while !(await runtime.isRunning) { guard ContinuousClock.now < deadline else { throw CoreFailure.deadline }; try await Task.sleep(for:.milliseconds(5)) }
            func create(_ name:String,_ id:Int) async throws -> String {
                let frames = TaskStreamFrames()
                try await first.exchange(taskRequest("tools/call",id:id,fields:",\"name\":\"\(name)\",\"arguments\":{}")) { try frames.append($0) }
                #expect(frames.events("notifications/tasks").isEmpty)
                let response = try #require(frames.values.last?.objectValue?["result"]?.objectValue)
                return try #require(response["taskId"]?.stringValue)
            }
            let good = try await create("slow_success",1), bad = try await create("slow_failure",2)
            let fields = ",\"notifications\":{\"taskIds\":[\"\(good)\",\"\(bad)\"]}"
            let selected = ",\"notifications\":{\"taskIds\":[\"\(good)\"]}"
            let a = TaskStreamFrames(), b = TaskStreamFrames(), c = TaskStreamFrames()
            let streamA = Task { try await first.exchange(taskRequest("subscriptions/listen",id:50,fields:selected)) { try a.append($0) } }
            let streamB = Task { try await second.exchange(taskRequest("subscriptions/listen",id:50,fields:fields)) { try b.append($0) } }
            let streamC = Task { try await foreign.exchange(taskRequest("subscriptions/listen",id:50,fields:fields)) { try c.append($0) } }
            listeners = [streamA,streamB,streamC]
            try await waitTaskCondition { [a,b,c].allSatisfy { !$0.events("notifications/subscriptions/acknowledged").isEmpty } && !a.task(good).isEmpty && !b.task(good).isEmpty && !b.task(bad).isEmpty }
            #expect(a.values.first?.objectValue?["method"]?.stringValue == "notifications/subscriptions/acknowledged")
            #expect(b.values.first?.objectValue?["method"]?.stringValue == "notifications/subscriptions/acknowledged")
            #expect(a.task(good).first?["status"]?.stringValue == "working" && b.task(bad).first?["status"]?.stringValue == "working")
            let selectedIDs = a.events("notifications/subscriptions/acknowledged").first?["notifications"]?.objectValue?["taskIds"]?.arrayValue?.compactMap(\.stringValue) ?? []
            #expect(selectedIDs == [good] && a.task(bad).isEmpty)
            let bothIDs = b.events("notifications/subscriptions/acknowledged").first?["notifications"]?.objectValue?["taskIds"]?.arrayValue?.compactMap(\.stringValue) ?? []
            #expect(bothIDs == [good,bad])
            let accepted = c.events("notifications/subscriptions/acknowledged").first?["notifications"]?.objectValue?["taskIds"]?.arrayValue?.compactMap(\.stringValue) ?? []
            #expect(!accepted.contains(good) && !accepted.contains(bad))
            allowSuccess.withLock { $0 = true }
            try await waitTaskCondition { a.task(good).contains { $0["status"]?.stringValue == "completed" } && b.task(good).contains { $0["status"]?.stringValue == "completed" } }
            for frames in [a,b] {
                let terminal = try #require(frames.task(good).last)
                #expect(terminal["taskId"]?.stringValue == good && terminal["status"]?.stringValue == "completed")
                #expect(terminal["result"]?.objectValue?["content"]?.arrayValue?.first?.objectValue?["text"]?.stringValue == "done")
                #expect(frames.task(good).map { $0["status"]?.stringValue }.first == "working")
            }
            try await first.finishSubscriptions(); try await streamA.value
            #expect(a.values.dropLast().contains { $0.objectValue?["method"]?.stringValue == "notifications/cancelled" })
            #expect(a.values.last?.objectValue?["result"]?.objectValue?["resultType"]?.stringValue == "complete")
            #expect(await server.activity.subscriptions == 2)
            allowFailure.withLock { $0 = true }
            try await waitTaskCondition { b.task(bad).contains { $0["status"]?.stringValue == "failed" } }
            let failed = try #require(b.task(bad).last)
            #expect(failed["taskId"]?.stringValue == bad && failed["status"]?.stringValue == "failed")
            #expect(failed["error"]?.objectValue?["message"]?.stringValue == "expected task failure")
            #expect(try failed["error"]?.objectValue?["code"]?.numberValue?.integer(as:Int.self,limits:.balanced) == -32603)
            #expect(!a.task(bad).contains { $0["status"]?.stringValue == "failed" })
            #expect(c.events("notifications/tasks").isEmpty)
            try await second.finishSubscriptions(); try await foreign.finishSubscriptions(); try await streamB.value; try await streamC.value
            try await first.close(); try await second.close(); try await foreign.close()
            await runtime.shutdown(); try await running.value
            let activity = await server.activity
            #expect(activity.subscriptions == 0 && activity.requests == 0 && activity.inspections == 0 && activity.bufferedBytes == 0 && activity.eventBytes == 0)
            #expect(!(await runtime.isRunning))
        } catch {
            allowSuccess.withLock { $0 = true }; allowFailure.withLock { $0 = true }
            for listener in listeners { listener.cancel() }
            try? await first.close(); try? await second.close(); try? await foreign.close()
            for listener in listeners { _ = await listener.result }
            await runtime.shutdown(); _ = await running.result
            throw error
        }
    }
}
