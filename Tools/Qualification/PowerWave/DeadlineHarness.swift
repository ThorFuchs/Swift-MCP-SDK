import Synchronization

final class Counts: Sendable {
    let state = Mutex([0, 0])
    func close() { state.withLock { $0[0] += 1 } }
    func timeout() { state.withLock { $0[1] += 1 } }
    var snapshot: [Int] { state.withLock { $0 } }
}
@main struct Harness {
    static func main() async {
        var n = 0
        for _ in 0..<32 {
            let counters = Counts(), gate = HTTPWriteDeadline(duration: .seconds(10))
            async let child: Void = gate.watch(close: { counters.close() }, onTimeout: { counters.timeout() })
            gate.complete(); await child
            precondition(gate.outcome == .completed && counters.snapshot == [0,0]); n += 1
        }
        for _ in 0..<32 {
            let counters = Counts(), gate = HTTPWriteDeadline(duration: .zero)
            await gate.watch(close: { counters.close() }, onTimeout: { counters.timeout() })
            gate.complete()
            precondition(gate.outcome == .expired && counters.snapshot == [1,1]); n += 1
        }
        for _ in 0..<32 {
            let counters = Counts(), gate = HTTPWriteDeadline(duration: .seconds(10))
            let task = Task { await gate.watch(close: { counters.close() }, onTimeout: { counters.timeout() }) }
            task.cancel(); await task.value; gate.complete()
            precondition(gate.outcome == .cancelled && counters.snapshot == [1,0]); n += 1
        }
        for _ in 0..<32 {
            let counters = Counts(), gate = HTTPWriteDeadline(duration: .zero)
            async let child: Void = gate.watch(close: { counters.close() }, onTimeout: { counters.timeout() })
            gate.complete(); await child
            let expected = gate.outcome == .expired ? [1,1] : [0,0]
            precondition(gate.outcome == .expired || gate.outcome == .completed)
            precondition(counters.snapshot == expected); n += 1
        }
        print("HTTP_WRITE_DEADLINE_CONTROLS=\(n) PASS")
    }
}
