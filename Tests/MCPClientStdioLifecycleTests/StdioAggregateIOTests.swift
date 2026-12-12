// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPClient
@testable import MCPClientStdio
import MCPProtocol
import Subprocess

private enum AggregateFixtureError: Error { case rendezvousDeadline }

private final class AggregateSignal: Sendable {
    private let pair = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    func send() { pair.continuation.yield(()); pair.continuation.finish() }
    func wait() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                var iterator = self.pair.stream.makeAsyncIterator()
                guard await iterator.next() != nil else { throw CancellationError() }
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                throw AggregateFixtureError.rendezvousDeadline
            }
            defer { group.cancelAll() }
            _ = try await group.next()
        }
    }
}

private final class AggregateGate: Sendable {
    private let pair = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    let entered = AggregateSignal()
    func park() async throws {
        entered.send()
        var iterator = pair.stream.makeAsyncIterator()
        guard await iterator.next() != nil else { throw CancellationError() }
        try Task.checkCancellation()
    }
    func open() { pair.continuation.yield(()); pair.continuation.finish() }
}

// Only synthetic IDs and fixed method names. Refusal probes also receive a
// finite result if the production gate regresses, so the test cannot pass
// merely because the peer ignored a request.
private let aggregatePeer = #"""
    printf '%s\n' READY >&2
    while IFS= read -r line; do
        case "$line" in
            *'"method":"notifications/cancelled"'*)
                printf '%s\n' CANCEL >&2
                continue ;;
        esac
        id=${line#*'"id":'}; id=${id%%,*}
        method=${line#*'"method":"'}; method=${method%%\"*}
        printf 'RX:%s:%s\n' "$method" "$id" >&2
        case "$method" in
            probe/pending)
                printf '{"jsonrpc":"2.0","method":"notifications/progress","params":{"progressToken":%s,"progress":1}}\n' "$id" ;;
            probe/complete|probe/refused|probe/recover)
                printf '{"jsonrpc":"2.0","id":%s,"result":{}}\n' "$id" ;;
            *) exit 41 ;;
        esac
    done
    printf '%s\n' CLEAN >&2
    exit 0
    """#

private func aggregateRequest(_ method: String, _ id: Int) -> OutgoingRequest {
    .init(id: .integer(JSONNumber(integer: id)), method: method, name: nil,
          body: Data(#"{"jsonrpc":"2.0","id":\#(id),"method":"\#(method)","params":{"_meta":{"progressToken":\#(id)}}}"#.utf8))
}

private final class AggregateLog: Sendable {
    let ready = AggregateSignal()
    let cancelled = AggregateSignal()
    private let storage = Mutex<[String]>([])
    func append(_ line: String) {
        storage.withLock { $0.append(line) }
        if line == "READY" { ready.send() }
        if line == "CANCEL" { cancelled.send() }
    }
    var lines: [String] { storage.withLock { $0 } }
}

private func withAggregatePeer(incomingFrames: Int = 16, outgoingFrames: Int = 16,
    _ body: @Sendable (StdioClientTransport, AggregateLog) async throws -> Void) async throws {
    let log = AggregateLog()
    let transport = StdioClientTransport(configuration: .init(executable: .path("/bin/sh"),
        arguments: ["-c", aggregatePeer], maximumPendingRequests: 8, maximumMessageBytes: 4096,
        standardError: { log.append($0) }),
        incomingBudget: .init(maximumFrames: incomingFrames, maximumBytes: 8192),
        outgoingBudget: .init(maximumFrames: outgoingFrames, maximumBytes: 8192))
    try await withThrowingTaskGroup(of: Void.self) { group in
        group.addTask { try await transport.run() }
        do {
            try await log.ready.wait()
            try await body(transport, log)
            transport.shutdown()
            try await group.waitForAll()
        } catch {
            transport.shutdown()
            group.cancelAll()
            throw error
        }
    }
    let idle = transport.ioSnapshot
    #expect(idle.incoming.frames == 0 && idle.incoming.bytes == 0)
    #expect(idle.outgoing.frames == 0 && idle.outgoing.bytes == 0)
    #expect(log.lines.first == "READY" && log.lines.last == "CLEAN")
}

private func waitForOutgoingDrain(_ transport: StdioClientTransport) async throws {
    let deadline = ContinuousClock.now + .seconds(10)
    while transport.ioSnapshot.outgoing.frames != 0 {
        guard ContinuousClock.now < deadline else { throw AggregateFixtureError.rendezvousDeadline }
        try await Task.sleep(for: .milliseconds(1))
    }
}

@Suite(.serialized, .timeLimit(.minutes(1))) struct StdioAggregateIOCases {
    @Test func ledgerAdmitsExactBoundariesAndRejectsAtomically() {
        var budget = StdioFrameBudget(maximumFrames: 3, maximumBytes: 100)
        let firstAdmission = budget.reserve(frames: 2, bytes: 75)
        #expect(firstAdmission)
        let secondAdmission = budget.reserve(frames: 1, bytes: 25)
        #expect(secondAdmission)
        let full = budget
        let excessFrameAdmission = budget.reserve(frames: 1, bytes: 0)
        #expect(!excessFrameAdmission)
        let excessByteAdmission = budget.reserve(frames: 0, bytes: 1)
        #expect(!excessByteAdmission)
        #expect(budget == full)
        budget.release(frames: 1, bytes: 25)
        let overflowByteAdmission = budget.reserve(frames: 1, bytes: Int.max)
        #expect(!overflowByteAdmission)
        let overflowFrameAdmission = budget.reserve(frames: Int.max, bytes: 0)
        #expect(!overflowFrameAdmission)
        #expect(budget.frames == 2 && budget.bytes == 75)
        budget.release(frames: 2, bytes: 75)
        #expect(budget.frames == 0 && budget.bytes == 0)
    }

    @Test func cancellationReservationRefusesSecondRequestAndSurvivesFirstWrite() async throws {
        try await withAggregatePeer(outgoingFrames: 2) { transport, log in
            let gate = AggregateGate()
            let owner = Task {
                try await transport.exchange(aggregateRequest("probe/pending", 71)) { _ in
                    try await gate.park()
                }
            }
            do {
                try await gate.entered.wait()
                #expect(transport.ioSnapshot.outgoing.frames >= 1)
                await #expect(throws: StdioClientTransportError.busy) {
                    try await transport.exchange(aggregateRequest("probe/refused", 72)) { _ in
                        Issue.record("refused request reached peer")
                    }
                }
                owner.cancel()
                gate.open()
                await #expect(throws: CancellationError.self) { try await owner.value }
                try await log.cancelled.wait()
                try await waitForOutgoingDrain(transport)
                try await transport.exchange(aggregateRequest("probe/recover", 73)) { _ in }
                #expect(log.lines.filter { $0 == "CANCEL" }.count == 1)
                #expect(!log.lines.contains("RX:probe/refused:72"))
            } catch {
                gate.open(); owner.cancel()
                _ = await owner.result
                throw error
            }
        }
    }

    @Test func deliveringFramesKeepAggregateCapacityUntilReceiversUnwind() async throws {
        try await withAggregatePeer(incomingFrames: 2) { transport, log in
            let firstGate = AggregateGate(), secondGate = AggregateGate()
            let first = Task {
                try await transport.exchange(aggregateRequest("probe/complete", 71)) { _ in
                    try await firstGate.park()
                }
            }
            let second = Task {
                try await transport.exchange(aggregateRequest("probe/complete", 72)) { _ in
                    try await secondGate.park()
                }
            }
            do {
                try await firstGate.entered.wait()
                try await secondGate.entered.wait()
                let full = transport.ioSnapshot.incoming
                #expect(full.frames == 2 && full.bytes > 0)
                await #expect(throws: StdioClientTransportError.busy) {
                    try await transport.exchange(aggregateRequest("probe/refused", 73)) { _ in
                        Issue.record("aggregate-overflow terminal reached callback")
                    }
                }
                #expect(transport.ioSnapshot.incoming == full)
                firstGate.open(); secondGate.open()
                try await first.value
                try await second.value
                #expect(transport.ioSnapshot.incoming.frames == 0)
                try await transport.exchange(aggregateRequest("probe/recover", 74)) { _ in }
                #expect(!log.lines.contains("CANCEL"))
            } catch {
                firstGate.open(); secondGate.open(); first.cancel(); second.cancel()
                _ = await first.result; _ = await second.result
                throw error
            }
        }
    }
}
