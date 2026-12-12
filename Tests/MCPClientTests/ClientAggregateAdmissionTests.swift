// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
@testable import MCPClient
import MCPProtocol

private enum AdmissionProbeFailure: Error { case deadline, receiver, prematureCompletion }

private final class AdmissionRendezvous: Sendable {
    private let entered = AsyncThrowingStream<Void, any Error>.makeStream(bufferingPolicy: .bufferingNewest(1))
    private let released = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    func park() async throws {
        entered.continuation.yield(())
        entered.continuation.finish()
        var iterator = released.stream.makeAsyncIterator()
        guard await iterator.next() != nil else { throw CancellationError() }
        try Task.checkCancellation()
    }
    func wait() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                var iterator = self.entered.stream.makeAsyncIterator()
                guard try await iterator.next() != nil else { throw CancellationError() }
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                throw AdmissionProbeFailure.deadline
            }
            defer { group.cancelAll() }
            _ = try await group.next()
        }
    }
    // Do not turn a request that failed before the host callback into a misleading
    // rendezvous deadline. Once park() has signalled entry, finish is a no-op.
    func observe<T: Sendable>(_ operation: @Sendable () async throws -> T) async throws -> T {
        do {
            let result = try await operation()
            entered.continuation.finish(throwing: AdmissionProbeFailure.prematureCompletion)
            return result
        } catch {
            entered.continuation.finish(throwing: error)
            throw error
        }
    }
    func open() { released.continuation.yield(()); released.continuation.finish() }
}

private enum AdmissionProbeInput: Sendable { case roots, extensionMethod }

private actor AdmissionProbeTransport: ClientTransport {
    private let mrtr: AdmissionProbeInput?
    private let parkFirst: AdmissionRendezvous?
    private(set) var exchanges = 0
    init(mrtr: AdmissionProbeInput? = nil, parkFirst: AdmissionRendezvous? = nil) {
        self.mrtr = mrtr; self.parkFirst = parkFirst
    }
    func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        exchanges += 1
        let first = exchanges == 1
        if first, let parkFirst { try await parkFirst.park() }
        let id = String(decoding: try WireCodec.write(request.id.value, limits: .balanced).result, as: UTF8.self)
        let result: String
        switch first ? mrtr : nil {
        case .roots:
            result = #"{"resultType":"input_required","requestState":"opaque-batch","inputRequests":{"probe":{"method":"roots/list"}}}"#
        case .extensionMethod:
            // Historical invalid Core envelope retained as an explicit negative.
            result = #"{"resultType":"input_required","requestState":"opaque-batch","inputRequests":{"probe":{"method":"example/input"}}}"#
        case nil:
            result = #"{"resultType":"complete"}"#
        }
        try await receive(Data(#"{"jsonrpc":"2.0","id":\#(id),"result":\#(result)}"#.utf8))
    }
}

@Suite(.serialized) struct ClientAggregateAdmissionCases {
    @Test func sharedLedgerRejectsAtomicallyAtEachBoundaryAndRecovers() throws {
        let budget = ClientIOAdmission(maximumExchanges: 2, maximumBytes: 100, maximumWork: 50)
        let a = ClientIOAdmission.Charge(exchanges: 1, bytes: 75, work: 40)
        let b = ClientIOAdmission.Charge(exchanges: 1, bytes: 25, work: 10)
        #expect(budget.reserve(a))
        #expect(budget.reserve(b))
        let full = budget.snapshot
        #expect(full == .init(exchanges: 2, bytes: 100, work: 50))
        #expect(!budget.reserve(.init(exchanges: 1)))
        #expect(!budget.reserve(.init(exchanges: 0, bytes: 1)))
        #expect(!budget.reserve(.init(exchanges: 0, work: 1)))
        #expect(!budget.reserve(.init(exchanges: 0, bytes: UInt64.max)))
        #expect(!budget.reserve(.init(exchanges: Int.max)))
        #expect(budget.snapshot == full)
        budget.release(a)
        #expect(budget.snapshot == b)
        budget.release(b)
        #expect(budget.snapshot == .init(exchanges: 0))
        #expect(budget.reserve(a))
        budget.release(a)
    }

    @Test func admissionCostArithmeticRejectsOverflow() {
        #expect(ClientIOAdmission.Charge.wire(input: 4, output: 5, retained: 6, work: 7)
            == .init(exchanges: 1, bytes: 15, work: 7))
        #expect(ClientIOAdmission.Charge.wire(input: UInt64.max, output: 1, retained: 0, work: 0) == nil)
        #expect(ClientIOAdmission.Charge.http(body: UInt64.max, responseLimit: 16) == nil)
        #expect(ClientIOAdmission.Charge.http(body: 0, responseLimit: Int.max) == nil)
        #expect(ClientIOAdmission.Charge.http(body: 0, responseLimit: 0) == nil)
        #expect(ClientIOAdmission.Charge.http(body: 10, responseLimit: 16)
            == .init(exchanges: 1, bytes: 65_556))
    }

    @Test func mrtrKeepsOneReservationAcrossSuspendedHostAndContinuation() async throws {
        let gate = AdmissionRendezvous()
        let budget = ClientIOAdmission(maximumExchanges: 1, maximumBytes: 1_073_741_824, maximumWork: 512_000_000)
        let transport = AdmissionProbeTransport(mrtr: .roots)
        let client = Client(transport: transport, configuration: .init(roots: {
            try await gate.park()
            return [Root(uri: "file:///probe", name: "probe")]
        }), maximumCatalogEntries: 10_000, exchangeAdmission: budget)
        let call = Task { try await gate.observe { try await client.request("example/probe") } }
        do {
            try await gate.wait()
            #expect(budget.snapshot.exchanges == 1)
            await #expect(throws: ClientError.invalidResponse("client exchange admission limit exceeded")) {
                _ = try await client.request("example/blocked")
            }
            #expect(await transport.exchanges == 1)
            await #expect(throws: ClientError.invalidResponse("client exchange admission limit exceeded")) {
                _ = try await client.answerInputRequests(try JSONObject())
            }
            #expect(budget.snapshot.exchanges == 1)
            gate.open()
            let result = try await call.value
            #expect(result.objectValue?["resultType"] == .string("complete"))
            #expect(await transport.exchanges == 2)
            #expect(budget.snapshot == .init(exchanges: 0))
            _ = try await client.request("example/recover")
            #expect(await transport.exchanges == 3)
        } catch {
            gate.open(); call.cancel(); _ = await call.result
            throw error
        }
    }

    @Test func frozenMRTRRejectsExtensionInputBeforeHostAndRefundsCapacity() async throws {
        let calls = Mutex(0)
        let budget = ClientIOAdmission.coreDefault()
        let transport = AdmissionProbeTransport(mrtr: .extensionMethod)
        let client = Client(transport: transport, configuration: .init(additionalInputHandlers: [
            "example/input": { _ in
                calls.withLock { $0 += 1 }
                return try JSONParser().parse(#"{"resultType":"complete"}"#)
            }
        ]), maximumCatalogEntries: 10_000, exchangeAdmission: budget)
        await #expect(throws: ClientError.invalidResponse("InputRequiredResult")) {
            _ = try await client.request("example/probe")
        }
        #expect(calls.withLock { $0 } == 0)
        #expect(await transport.exchanges == 1)
        #expect(budget.snapshot == .init(exchanges: 0))
    }

    @Test func cancellationAndRefusalReleaseOnlyTheOwnedReservation() async throws {
        let gate = AdmissionRendezvous()
        let budget = ClientIOAdmission(maximumExchanges: 1, maximumBytes: 1_073_741_824, maximumWork: 512_000_000)
        let transport = AdmissionProbeTransport(parkFirst: gate)
        let client = Client(transport: transport, maximumCatalogEntries: 10_000, exchangeAdmission: budget)
        let call = Task { try await client.request("example/pending") }
        do {
            try await gate.wait()
            let full = budget.snapshot
            await #expect(throws: ClientError.invalidResponse("client exchange admission limit exceeded")) {
                _ = try await client.request("example/refused")
            }
            #expect(budget.snapshot == full)
            #expect(await transport.exchanges == 1)
            call.cancel(); gate.open()
            await #expect(throws: CancellationError.self) { _ = try await call.value }
            #expect(budget.snapshot == .init(exchanges: 0))
            _ = try await client.request("example/recover")
            #expect(await transport.exchanges == 2)
            #expect(budget.snapshot == .init(exchanges: 0))
        } catch {
            gate.open(); call.cancel(); _ = await call.result
            throw error
        }
    }

    @Test func byteAndWorkAdmissionRefuseBeforeTransport() async throws {
        for budget in [
            ClientIOAdmission(maximumExchanges: 2, maximumBytes: 1, maximumWork: 512_000_000),
            ClientIOAdmission(maximumExchanges: 2, maximumBytes: 1_073_741_824, maximumWork: 1)
        ] {
            let transport = AdmissionProbeTransport()
            let client = Client(transport: transport, maximumCatalogEntries: 10_000, exchangeAdmission: budget)
            await #expect(throws: ClientError.invalidResponse("client exchange admission limit exceeded")) {
                _ = try await client.request("example/probe")
            }
            #expect(await transport.exchanges == 0)
            #expect(budget.snapshot == .init(exchanges: 0))
        }
    }
}


// Deliberately delivers a late peer reply even after local retirement.
// This fixture does not enforce the boundary on behalf of the Client.
private actor RetiredClientProbeTransport: ClientTransport, ClientLifetimeChecking {
    nonisolated private let retired = Mutex(false)
    nonisolated let mirrorsToolParameters = true
    private let gate: AdmissionRendezvous?
    private let mrtr: Bool
    private(set) var exchanges = 0

    init(gate: AdmissionRendezvous? = nil, mrtr: Bool = false) {
        self.gate = gate; self.mrtr = mrtr
    }
    nonisolated func retire() { retired.withLock { $0 = true } }
    nonisolated func checkClientLifetime() throws {
        if retired.withLock({ $0 }) { throw CancellationError() }
    }

    func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        exchanges += 1
        let first = exchanges == 1
        if !first, let gate { try await gate.park() }
        let id = String(decoding: try WireCodec.write(request.id.value, limits: .balanced).result, as: UTF8.self)
        let result: String
        if request.method == "tools/list" {
            let name = first ? "original" : "late"
            result = #"{"resultType":"complete","ttlMs":0,"cacheScope":"private","tools":[{"name":"\#(name)","inputSchema":{"type":"object"}}]}"#
        } else if mrtr && first {
            result = #"{"resultType":"input_required","requestState":"old-state","inputRequests":{"first":{"method":"roots/list"},"second":{"method":"sampling/createMessage","params":{"messages":[],"maxTokens":8}}}}"#
        } else {
            result = #"{"resultType":"complete"}"#
        }
        try await receive(Data(#"{"jsonrpc":"2.0","id":\#(id),"result":\#(result)}"#.utf8))
    }
}

@Suite(.serialized) struct ClientRetirementCases {
    @Test func lateCatalogCannotPublishAndRetiredClientCannotDispatch() async throws {
        let gate = AdmissionRendezvous()
        let transport = RetiredClientProbeTransport(gate: gate)
        let client = Client(transport: transport)
        #expect(try await client.listTools().items.map(\.name) == ["original"])
        let before = await client.catalogRetentionSnapshot
        #expect(before.entries == 1)
        let listing = Task { try await client.listTools() }
        do {
            try await gate.wait()
            transport.retire()
            gate.open()
            await #expect(throws: CancellationError.self) { _ = try await listing.value }
            #expect(await client.catalogRetentionSnapshot == before)
            await #expect(throws: CancellationError.self) {
                _ = try await client.callTool("original")
            }
            await #expect(throws: CancellationError.self) {
                _ = try await Client(transport: transport).request("example/refused")
            }
            #expect(await transport.exchanges == 2)
            let fresh = Client(transport: RetiredClientProbeTransport())
            #expect(try await fresh.listTools().items.map(\.name) == ["original"])
        } catch {
            gate.open(); listing.cancel(); _ = await listing.result
            throw error
        }
    }

    @Test func retirementDuringMRTRStopsLaterHandlersAndReplay() async throws {
        let gate = AdmissionRendezvous()
        let transport = RetiredClientProbeTransport(mrtr: true)
        let calls = Mutex<[String]>([])
        let budget = ClientIOAdmission.coreDefault()
        // InputRequests is an object map; whichever typed handler is visited first
        // parks. Retirement must prevent the other handler, independent of key order.
        let client = Client(transport: transport, configuration: .init(sampling: { _ in
            let first = calls.withLock { rows in rows.append("second"); return rows.count == 1 }
            if first { try await gate.park() }
            return try .text("sample", model: "fixture")
        }, roots: {
            let first = calls.withLock { rows in rows.append("first"); return rows.count == 1 }
            if first { try await gate.park() }
            return [Root(uri: "file:///probe", name: "probe")]
        }), maximumCatalogEntries: 10_000, exchangeAdmission: budget)
        let call = Task { try await gate.observe { try await client.request("example/probe") } }
        do {
            try await gate.wait()
            let entered = calls.withLock { $0 }
            try #require(entered == ["first"] || entered == ["second"])
            transport.retire()
            gate.open()
            await #expect(throws: CancellationError.self) { _ = try await call.value }
            #expect(calls.withLock { $0 } == entered)
            #expect(await transport.exchanges == 1)
            #expect(budget.snapshot == .init(exchanges: 0))
            await #expect(throws: CancellationError.self) {
                _ = try await client.answerInputRequests(try JSONObject())
            }
            #expect(calls.withLock { $0 } == entered)
        } catch {
            gate.open(); call.cancel(); _ = await call.result
            throw error
        }
    }
}


@Suite struct ClientIdentifierExhaustionCases {
    @Test func lastMachineIntegerIsUsedOnceAndFurtherCallsRefuseWithoutDispatch() async throws {
        let transport = AdmissionProbeTransport()
        let budget = ClientIOAdmission.coreDefault()
        let client = Client(transport: transport, maximumCatalogEntries: 10_000,
                            exchangeAdmission: budget, initialRequestID: Int.max)
        #expect(try await client.request("example/last").objectValue?["resultType"] == .string("complete"))
        for _ in 0..<2 {
            await #expect(throws: ClientError.invalidResponse("client request identifier exhausted")) {
                _ = try await client.request("example/never")
            }
        }
        #expect(await transport.exchanges == 1)
        #expect(budget.snapshot == .init(exchanges: 0))
    }
}
