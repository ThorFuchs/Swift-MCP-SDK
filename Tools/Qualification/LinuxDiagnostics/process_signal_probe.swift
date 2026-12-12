// SPDX-License-Identifier: Apache-2.0
// Standalone Linux mechanism witness; not an SDK or curl lifecycle test.
import Foundation
import Glibc

struct ProbeFailure: Error, CustomStringConvertible {
    let description: String
    init(_ text: String) { description = text }
}
func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw ProbeFailure(message) }
}
func status(_ pid: Int32) throws -> [String: String] {
    let raw = try String(contentsOfFile: "/proc/\(pid)/status", encoding: .utf8)
    let keys: Set<String> = ["Name", "State", "SigBlk", "SigPnd", "ShdPnd", "SigIgn", "SigCgt"]
    var result: [String: String] = [:]
    for line in raw.split(separator: "\n") {
        let fields = line.split(separator: ":", maxSplits: 1)
        if fields.count == 2, keys.contains(String(fields[0])) {
            result[String(fields[0])] = fields[1].trimmingCharacters(in: .whitespaces)
        }
    }
    return result
}
func hasTerm(_ hex: String?) throws -> Bool {
    guard let hex, let mask = UInt64(hex, radix: 16) else { throw ProbeFailure("missing/invalid signal mask") }
    return mask & (UInt64(1) << UInt64(SIGTERM - 1)) != 0
}
func snapshot(_ pid: Int32) -> [String: String] {
    (try? status(pid)) ?? [:]
}
func launch(_ reset: Bool) throws -> Process {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: reset ? "/usr/bin/env" : "/usr/bin/sleep")
    process.arguments = reset ? ["--default-signal=TERM", "/usr/bin/sleep", "3"] : ["3"]
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    var term = sigset_t(), previous = sigset_t()
    try require(sigemptyset(&term) == 0 && sigaddset(&term, SIGTERM) == 0, "construct mask")
    try require(pthread_sigmask(SIG_BLOCK, &term, &previous) == 0, "block launch thread SIGTERM")
    do { try process.run() } catch {
        let rc = pthread_sigmask(SIG_SETMASK, &previous, nil)
        try require(rc == 0, "restore launch thread mask after failure")
        throw error
    }
    try require(pthread_sigmask(SIG_SETMASK, &previous, nil) == 0, "restore launch thread mask")
    return process
}
func probe(reset: Bool) throws {
    let process = try launch(reset)
    let label = reset ? "RESET_CONTROL" : "INHERITED_BLOCKED_CONTROL"
    let pid = process.processIdentifier
    let clock = ContinuousClock()
    // Child is finite even if SIGTERM is blocked. Never signal unrelated PIDs.
    let joinBy = clock.now.advanced(by: .seconds(6))
    defer {
        while process.isRunning && clock.now < joinBy { Thread.sleep(forTimeInterval: 0.02) }
        if process.isRunning { print("\(label) JOIN_NOT_OBSERVED"); exit(2) }
    }
    let readyBy = clock.now.advanced(by: .milliseconds(500))
    var before = snapshot(pid)
    while before["Name"] != "sleep" && clock.now < readyBy && process.isRunning {
        Thread.sleep(forTimeInterval: 0.01); before = snapshot(pid)
    }
    try require(before["Name"] == "sleep", "actual sleep child not observed")
    let blocked = try hasTerm(before["SigBlk"])
    print("\(label) before: \(before.sorted { $0.key < $1.key })")
    try require(blocked != reset, "unexpected child SIGTERM mask")
    if reset { try require(try !hasTerm(before["SigIgn"]), "SIGTERM disposition not reset") }
    let start = clock.now
    process.terminate()
    let observeBy = start.advanced(by: .milliseconds(500))
    while process.isRunning && clock.now < observeBy { Thread.sleep(forTimeInterval: 0.01) }
    let during = snapshot(pid)
    print("\(label) after terminate: running=\(process.isRunning) elapsed=\(start.duration(to: clock.now)) \(during.sorted { $0.key < $1.key })")
    if reset {
        try require(!process.isRunning, "reset control failed to terminate promptly")
        try require(process.terminationReason == .uncaughtSignal && process.terminationStatus == SIGTERM, "wrong termination result")
    } else {
        try require(process.isRunning, "blocked control unexpectedly exited")
        let pending = try hasTerm(during["ShdPnd"]) || hasTerm(during["SigPnd"])
        try require(pending, "SIGTERM not observed pending")
        // Do not turn a failed termination into a pass with SIGKILL.
        while process.isRunning && clock.now < joinBy { Thread.sleep(forTimeInterval: 0.02) }
        try require(!process.isRunning, "finite child did not join")
        try require(process.terminationReason == .exit && process.terminationStatus == 0, "unexpected finite-child exit")
    }
    print("\(label) joined reason=\(process.terminationReason.rawValue) exit=\(process.terminationStatus)")
}

do {
    try probe(reset: false)
    try probe(reset: true)
    print("PASS_SIGNAL_MASK_MECHANISM_ONLY")
} catch {
    print("HOLD: \(error)")
    exit(1)
}
