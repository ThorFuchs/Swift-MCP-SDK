// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
@testable import MCPClient
import MCPProtocol

private enum AdmissionProbeFailure: Error { case deadline, receiver }

private final class AdmissionRendezvous: Sendable {
    private let entered = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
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
                guard await iterator.next() != nil else { throw CancellationError() }
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                throw AdmissionProbeFailure.deadline
            }
            defer { group.cancelAll() }
            _ = try await group.next()
        }
    }
    func open() { released.continuation.yield(()); released.continuation.finish() }
}

private actor AdmissionProbeTransport: ClientTransport {
    private let mrtr: Bool
    private let parkFirst: AdmissionRendezvous?
    private(set) var exchanges = 0
    init(mrtr: Bool = false, parkFirst: AdmissionRendezvous? = nil) {
        self.mrtr = mrtr; self.parkFirst = parkFirst
    }
    func exchange(_ request: OutgoingRequest, receive: @escaping @Sendable (Data) async throws -> Void) async throws {
        exchanges += 1
        let first = exchanges == 1
        if first, let parkFirst { try await parkFirst.park() }
        let id = String(decoding: try WireCodec.write(request.id.value, limits: .balanced).result, as: UTF8.self)
        let result = first && mrtr
            ? #"{"resultType":"input_required","requestState":"opaque-batch","inputRequests":{"probe":{"method":"example/input"}}}"#
            : #"{"resultType":"complete"}"#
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
        let transport = AdmissionProbeTransport(mrtr: true)
        let client = Client(transport: transport, configuration: .init(additionalInputHandlers: [
            "example/input": { _ in
                try await gate.park()
                return try JSONParser().parse(#"{"resultType":"complete"}"#)
            }
        ]), maximumCatalogEntries: 10_000, exchangeAdmission: budget)
        let call = Task { try await client.request("example/probe") }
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
