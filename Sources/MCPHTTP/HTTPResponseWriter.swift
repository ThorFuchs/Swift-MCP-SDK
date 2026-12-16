// SPDX-License-Identifier: Apache-2.0
import Foundation
import HummingbirdCore
import HTTPTypes
import NIOCore
import MCPProtocol
import MCPServer

/// Single-slot rendezvous: the producer's sink settles only after actual writing.
/// Pending bytes and the in-flight frame share one finite maximum. Cancellation
/// closes continuations once; no fire-and-forget writer or unowned task exists.
actor HTTPResponseMailbox {
    struct Frame: Sendable { let bytes: Data; let status: Int }
    let maximumBytes: Int
    private var responseStatus = 200
    private var frame: Frame?
    private var reader: CheckedContinuation<Frame?, any Error>?
    private var writer: CheckedContinuation<Void, any Error>?
    private var preparing = false
    private var ended = false
    private var completed = false, failed = false
    private var writeStarted:ContinuousClock.Instant?
    private var writeEvidence: HTTPWriteTrace.Binding?
    private var completion:CheckedContinuation<Void, any Error>?
    // One writer waiter and one watchdog waiter; registered under actor isolation.
    private var frameWake: HTTPCompletionSignal?
    private var monitorWake: HTTPCompletionSignal?
    init(maximumBytes: Int) { self.maximumBytes = maximumBytes }
    func observeError(_ error:ModernProtocolError) {
        switch error {
        case .standard(.methodNotFound):responseStatus = 404
        case .standard(.internalError):responseStatus = 200
        default:responseStatus = 400
        }
    }
    func send(_ data: Data) async throws {
        try Task.checkCancellation()
        guard !ended, !preparing, writer == nil, frame == nil, data.count <= maximumBytes else { throw CoreFailure.disconnected }
        preparing = true
        defer { preparing = false }
        // Core supplies exact error metadata from the error it encoded. No
        // response reparsing, independent JSON account or invented report.
        let next = Frame(bytes:data,status:responseStatus)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation:CheckedContinuation<Void, any Error>) in
                guard !ended else { continuation.resume(throwing:CoreFailure.disconnected); return }
                writer = continuation
                if let reader { self.reader = nil; reader.resume(returning:next) }
                else { frame = next; frameWake?.signal() }
            }
        } onCancel: { self.cancel() }
    }
    func next() async throws -> Frame? {
        try Task.checkCancellation()
        return try await withTaskCancellationHandler {
            if failed { throw CoreFailure.disconnected }
            if let frame { self.frame = nil; return frame }
            if ended { return nil }
            return try await withCheckedThrowingContinuation { continuation in
                guard reader == nil else { continuation.resume(throwing:CoreFailure.duplicate); return }
                reader = continuation
            }
        } onCancel: { self.cancel() }
    }
    enum Poll:Sendable { case frame(Frame), waiting, finished }
    func poll() throws -> Poll {
        if failed { throw CoreFailure.disconnected }
        if let frame { self.frame = nil; return .frame(frame) }
        return ended ? .finished : .waiting
    }
    /// Atomically register after checking the mailbox, so a producer finish or
    /// send between the caller's check and suspension cannot be lost. Heartbeat
    /// and request lifetime remain independent absolute deadlines.
    func poll(until deadline: ContinuousClock.Instant) async throws -> Poll {
        try Task.checkCancellation()
        guard frameWake == nil, reader == nil else { throw CoreFailure.duplicate }
        let current = try poll()
        guard case .waiting = current else { return current }
        let wake = HTTPCompletionSignal()
        frameWake = wake
        defer { frameWake = nil }
        try await wake.wait(until: deadline)
        return try poll()
    }
    enum MonitorStep: Sendable {
        case settled, writeExpired(WriteExpiry), lifetimeExpired
        case wait(HTTPCompletionSignal, ContinuousClock.Instant)
    }
    /// Register the watchdog's next wait in the same actor turn as its
    /// deadline/settlement election. Acknowledgement cannot expire an old frame.
    func monitorStep(until lifetime: ContinuousClock.Instant, writeTimeout: Duration) -> MonitorStep {
        if isCompleted { return .settled }
        if let expiry = expireWriteElection(writeTimeout) { return .writeExpired(expiry) }
        if ContinuousClock.now >= lifetime {
            fail()
            return .lifetimeExpired
        }
        let wake = HTTPCompletionSignal()
        monitorWake = wake
        let next = writeStarted.map { min(lifetime, $0.advanced(by: writeTimeout)) } ?? lifetime
        return .wait(wake, next)
    }
    private func notifyMonitor() { monitorWake?.signal(); monitorWake = nil }
    private func clearWriteEvidence(_ phase: HTTPWriteTrace.Phase) {
        writeEvidence?.record(phase); writeEvidence = nil
    }
    func endWrite() { writeStarted = nil; clearWriteEvidence(.completed); notifyMonitor() }
    func acknowledge() { writeStarted = nil; clearWriteEvidence(.completed); let c = writer; writer = nil; c?.resume(); notifyMonitor() }
    func beginWrite(evidence: HTTPWriteTrace.Binding? = nil) throws {
        guard !isCompleted else { throw CoreFailure.disconnected }
        writeEvidence?.trace.invalidate() // an unretired observed generation is invalid evidence
        writeStarted = .now
        writeEvidence = evidence
        if let started = writeStarted { evidence?.record(.armed, at:started) }
        notifyMonitor()
    }
    // Election and failure are one actor turn: a concurrent acknowledgement
    // must not be followed by timeout of the already acknowledged frame.
    struct WriteExpiry: Sendable { let evidence: HTTPWriteTrace.Binding? }
    func expireWriteElection(_ duration:Duration) -> WriteExpiry? {
        guard !isCompleted, let started = writeStarted,
              ContinuousClock.now >= started.advanced(by: duration) else { return nil }
        // Capture the exact winning write before fail() clears observation state.
        let winner = writeEvidence
        clearWriteEvidence(.expired)
        fail()
        return WriteExpiry(evidence:winner)
    }
    func expireWrite(_ duration:Duration) -> Bool { expireWriteElection(duration) != nil }
    func failIfPending() -> Bool {
        guard !isCompleted else { return false }
        fail()
        return true
    }
    var isCompleted:Bool { completed || failed }
    func writingFinished() {
        // Completion and abort are exclusive. A late writer return after
        // deadline/cancellation must not overwrite the failure election.
        guard !isCompleted else { return }
        completed = true; writeStarted = nil; clearWriteEvidence(.completed)
        let c = completion; completion = nil; c?.resume()
        frameWake?.signal(); notifyMonitor()
    }
    func waitForCompletion() async throws {
        if failed { throw CoreFailure.disconnected }; if completed { return }
        try await withCheckedThrowingContinuation { (c:CheckedContinuation<Void, any Error>) in
            guard completion == nil else { c.resume(throwing:CoreFailure.duplicate); return }
            completion = c
        }
    }
    func finish() { ended = true; let c = reader; reader = nil; c?.resume(returning:nil); frameWake?.signal() }
    func fail() {
        guard !isCompleted else { return }
        clearWriteEvidence(.aborted); failed = true; writeStarted = nil
        let c = completion; completion = nil; c?.resume(throwing:CoreFailure.disconnected)
        ended = true; frame = nil; let r = reader; reader = nil; let w = writer; writer = nil
        r?.resume(throwing:CoreFailure.disconnected); w?.resume(throwing:CoreFailure.disconnected)
        frameWake?.signal(); notifyMonitor()
    }
    // A cancellation handler cannot await an actor. This synchronous signal
    // wakes its owned task via an AsyncStream; see HTTPMailboxCancellation below.
    nonisolated let cancellation = HTTPMailboxCancellation()
    nonisolated func cancel() { cancellation.signal() }
}
/// Sendable cancellation signal only; the request's structured child consumes it.
final class HTTPMailboxCancellation: Sendable {
    let stream: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation
    init() { let pair = AsyncStream<Void>.makeStream(bufferingPolicy:.bufferingNewest(1)); stream = pair.stream; continuation = pair.continuation }
    func signal() { continuation.yield(()); continuation.finish() }
}

extension HTTPStaticResponse {
    /// - Parameter closing: announce `Connection: close`, for responses after which the
    ///   connection cannot carry another request (for example an unread request body).
    func send(_ sender: consuming HummingbirdCore.ResponseWriter, closing: Bool = false,
              channel: any Channel, ioMilliseconds: Int64,
              onTimeout: @escaping @Sendable () async -> Void,
              observe: (@Sendable (HTTPBodyWriteObservation) -> Void)? = nil,
              trace: HTTPWriteTrace? = nil, scope: HTTPWriteTrace.Scope? = nil) async throws {
        var response = HTTPResponse(status:.init(code:status))
        for field in fields { response.headerFields.append(.init(name:HTTPField.Name(field.name)!, value:field.value)) }
        if closing { response.headerFields[.connection] = "close" }
        response.headerFields[.contentLength] = String(body.count)
        response.headerFields[.cacheControl] = "no-store"
        try Task.checkCancellation()
        let invocation = (observe != nil || trace != nil) ? HTTPWriteTrace.Invocation(.staticResponse) : nil
        let evidence = trace?.bind(invocation, scope:scope)
        let deadline = HTTPWriteDeadline(duration: .milliseconds(ioMilliseconds), evidence:evidence)
        async let watchdog: Void = deadline.watch(close: { channel.close(promise: nil) }, onTimeout: onTimeout)
        let event = invocation.map { HTTPBodyWriteObservation(id:$0.id, bytes:body.count, phase:.entered, at:.now, kind:.staticResponse) }
        if let event { evidence?.record(.callbackEntered, at:event.at); observe?(event) }
        var sdkReturned = false
        defer { evidence?.record(sdkReturned ? .sdkReturned : .sdkThrew) }
        var joined = false
        var returned = false
        do {
            try await sender.write(response: response, body: .init(byteBuffer: ByteBuffer(bytes: body)))
            returned = true
            deadline.complete()
            if let event { let terminal = event.ending(.returned); evidence?.record(.callbackReturned, at:terminal.at); observe?(terminal) }
            await watchdog
            if !joined { joined = true; evidence?.record(.watchdogJoined) }
            try deadline.requireCompleted()
            sdkReturned = true
        } catch {
            deadline.complete()
            if !returned, let event { let terminal = event.ending(.threw); evidence?.record(.callbackThrew, at:terminal.at); observe?(terminal) }
            await watchdog
            if !joined { joined = true; evidence?.record(.watchdogJoined) }
            try deadline.requireCompleted()
            throw error
        }
    }
}

private extension HTTPWriteDeadline {
    func requireCompleted() throws {
        switch outcome {
        case .completed: try Task.checkCancellation()
        case .expired: throw CoreFailure.deadline
        case .cancelled: throw CancellationError()
        case .pending: throw CoreFailure.invalidState
        }
    }
}

/// The move-only head writer stays in its current owning task. The structured
/// watchdog never captures it; it can only close the actual child channel.
enum HTTPResponseHeadWriter {
    static func write(_ sender: consuming HummingbirdCore.ResponseWriter, head: HTTPResponse,
                      channel: any Channel, ioMilliseconds: Int64,
                      onTimeout: @escaping @Sendable () async -> Void,
                      observe: (@Sendable (HTTPBodyWriteObservation) -> Void)? = nil,
              trace: HTTPWriteTrace? = nil, scope: HTTPWriteTrace.Scope? = nil) async throws -> some ResponseBodyWriter {
        try Task.checkCancellation()
        let invocation = (observe != nil || trace != nil) ? HTTPWriteTrace.Invocation(.head) : nil
        let evidence = trace?.bind(invocation, scope:scope)
        let deadline = HTTPWriteDeadline(duration: .milliseconds(ioMilliseconds), evidence:evidence)
        async let watchdog: Void = deadline.watch(close: { channel.close(promise: nil) }, onTimeout: onTimeout)
        let event = invocation.map { HTTPBodyWriteObservation(id:$0.id, bytes:0, phase:.entered, at:.now, kind:.head) }
        if let event { evidence?.record(.callbackEntered, at:event.at); observe?(event) }
        var sdkReturned = false
        defer { evidence?.record(sdkReturned ? .sdkReturned : .sdkThrew) }
        var joined = false
        var returned = false
        do {
            let writer = try await sender.writeHead(head)
            returned = true
            deadline.complete()
            if let event { let terminal = event.ending(.returned); evidence?.record(.callbackReturned, at:terminal.at); observe?(terminal) }
            await watchdog
            if !joined { joined = true; evidence?.record(.watchdogJoined) }
            try deadline.requireCompleted()
            sdkReturned = true
            return writer
        } catch {
            deadline.complete()
            if !returned, let event { let terminal = event.ending(.threw); evidence?.record(.callbackThrew, at:terminal.at); observe?(terminal) }
            await watchdog
            if !joined { joined = true; evidence?.record(.watchdogJoined) }
            try deadline.requireCompleted()
            throw error
        }
    }
}

/// Internal observation only. The public transport initializer has no observer.
/// Record actual head, data body, SSE keepalive, finish and batched static
/// response invocation boundaries; not kernel or internal continuation traces.
struct HTTPBodyWriteObservation: Sendable {
    enum Phase: Sendable, Equatable { case entered, returned, threw }
    enum Kind: Sendable, Equatable { case head, body, staticResponse, keepalive, finish }
    let id: UUID
    let bytes: Int
    let phase: Phase
    let at: ContinuousClock.Instant
    let kind: Kind
    init(id: UUID, bytes: Int, phase: Phase, at: ContinuousClock.Instant, kind: Kind = .body) {
        self.id = id; self.bytes = bytes; self.phase = phase; self.at = at; self.kind = kind
    }
    func ending(_ phase: Phase) -> Self {
        .init(id:id,bytes:bytes,phase:phase,at:.now,kind:kind)
    }
}
typealias HTTPBodyWriteObserver = @Sendable (any Channel, HTTPBodyWriteObservation) -> Void

/// The structured writer task exclusively owns the response body writer.
enum HTTPStreamWriter {
    static func write<W: ResponseBodyWriter>(_ initialWriter: consuming W, first:HTTPResponseMailbox.Frame,streaming:Bool,mailbox:HTTPResponseMailbox,maximumBytes:Int,ioMilliseconds:Int64,maximumTicks:Int,observeBodyWrite:(@Sendable (HTTPBodyWriteObservation) -> Void)? = nil, trace:HTTPWriteTrace? = nil, scope:HTTPWriteTrace.Scope? = nil) async throws {
        var writer = initialWriter
        var current:HTTPResponseMailbox.Frame? = first
        let lifetime = ContinuousClock.now.advanced(by:.milliseconds(Int64(maximumTicks) * 10))
        let heartbeat = Duration.milliseconds(max(10,min(ioMilliseconds / 2,10_000)))
        var nextHeartbeat = ContinuousClock.now.advanced(by:heartbeat)
        do {
            while let frame = current {
                try Task.checkCancellation()
                let bytes = ByteBuffer(bytes: streaming ? try SSEFrame.message(Array(frame.bytes),maximumBytes:maximumBytes+8) : Array(frame.bytes))
                let invocation = (observeBodyWrite != nil || trace != nil) ? HTTPWriteTrace.Invocation(.body) : nil
                let evidence = trace?.bind(invocation, scope:scope)
                try await mailbox.beginWrite(evidence:evidence)
                if let invocation {
                    let event = HTTPBodyWriteObservation(id:invocation.id,bytes:bytes.readableBytes,phase:.entered,at:.now,kind:.body)
                    evidence?.record(.callbackEntered, at:event.at); observeBodyWrite?(event)
                    do {
                        try await writer.write(bytes)
                        let terminal = event.ending(.returned)
                        evidence?.record(.callbackReturned, at:terminal.at); observeBodyWrite?(terminal)
                    } catch {
                        let terminal = event.ending(.threw)
                        evidence?.record(.callbackThrew, at:terminal.at); observeBodyWrite?(terminal)
                        throw error
                    }
                } else {
                    try await writer.write(bytes)
                }
                await mailbox.acknowledge()
                if streaming {
                    waiting: while true {
                        try Task.checkCancellation()
                        switch try await mailbox.poll(until:min(lifetime,nextHeartbeat)) {
                        case .frame(let frame): current = frame; break waiting
                        case .finished: current = nil; break waiting
                        case .waiting:
                            guard ContinuousClock.now < lifetime else { throw CoreFailure.deadline }
                            if ContinuousClock.now >= nextHeartbeat {
                                let comment = ByteBuffer(bytes:SSEFrame.keepalive())
                                let invocation = (observeBodyWrite != nil || trace != nil) ? HTTPWriteTrace.Invocation(.keepalive) : nil
                                let evidence = trace?.bind(invocation, scope:scope)
                                try await mailbox.beginWrite(evidence:evidence)
                                if let invocation {
                                    let event = HTTPBodyWriteObservation(id:invocation.id,bytes:comment.readableBytes,phase:.entered,at:.now,kind:.keepalive)
                                    evidence?.record(.callbackEntered, at:event.at); observeBodyWrite?(event)
                                    do {
                                        try await writer.write(comment)
                                        let terminal = event.ending(.returned)
                                        evidence?.record(.callbackReturned, at:terminal.at); observeBodyWrite?(terminal)
                                    } catch {
                                        let terminal = event.ending(.threw)
                                        evidence?.record(.callbackThrew, at:terminal.at); observeBodyWrite?(terminal)
                                        throw error
                                    }
                                } else {
                                    try await writer.write(comment)
                                }
                                await mailbox.endWrite()
                                nextHeartbeat = ContinuousClock.now.advanced(by:heartbeat)
                            }
                        }
                    }
                } else { current = try await mailbox.next() }
                if !streaming && current != nil { throw CoreFailure.invalidOutput }
            }
            let invocation = (observeBodyWrite != nil || trace != nil) ? HTTPWriteTrace.Invocation(.finish) : nil
            let evidence = trace?.bind(invocation, scope:scope)
            try await mailbox.beginWrite(evidence:evidence)
            if let invocation {
                let event = HTTPBodyWriteObservation(id:invocation.id,bytes:0,phase:.entered,at:.now,kind:.finish)
                evidence?.record(.callbackEntered, at:event.at); observeBodyWrite?(event)
                do {
                    try await writer.finish(nil)
                    let terminal = event.ending(.returned)
                    evidence?.record(.callbackReturned, at:terminal.at); observeBodyWrite?(terminal)
                } catch {
                    let terminal = event.ending(.threw)
                    evidence?.record(.callbackThrew, at:terminal.at); observeBodyWrite?(terminal)
                    throw error
                }
            } else {
                try await writer.finish(nil)
            }
            await mailbox.writingFinished()
        } catch { await mailbox.fail(); throw error }
    }
}
