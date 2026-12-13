// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization

/// Internal, opt-in qualification recorder. Stores only identities and monotonic
/// instants, never payloads, headers, credentials, or user callbacks. No tasks.
/// The recorder never calls back into an election lock, actor, or channel.
final class HTTPWriteTrace: Sendable {
    enum Kind: String, Sendable { case head, body, staticResponse, keepalive, finish }
    enum Phase: String, Sendable {
        case channelAccepted, channelReleased, channelCloseFailed
        case connectionEntered, connectionReleased, stopWatcherReleased, listenerJoined
        case exchangeEntered, exchangeExited, ownerAttached, ownerRemoved, senderTaken
        case producerEntered, producerExited, monitorEntered, monitorExited, childrenJoined
        case armed, callbackEntered, callbackReturned, callbackThrew
        case completed, expired, cancelled, aborted
        case deadlineCloseRequested, cancellationCloseRequested, otherCloseRequested
        case timeoutHookReturned, watchdogJoined, sdkReturned, sdkThrew
        case testPeerClose, testRecovery
    }
    struct Scope: Sendable, Equatable {
        let channel: UUID
        let exchange: UUID
    }
    struct Invocation: Sendable, Equatable {
        let id: UUID
        let kind: Kind
        init(_ kind: Kind, id: UUID = UUID()) { self.kind = kind; self.id = id }
    }
    struct Binding: Sendable {
        let trace: HTTPWriteTrace
        let scope: Scope
        let invocation: Invocation
        func record(_ phase: Phase, at: ContinuousClock.Instant = .now) {
            trace.record(phase, channel: scope.channel, exchange: scope.exchange,
                         invocation: invocation, at: at)
        }
    }
    struct Event: Sendable, Equatable {
        let ordinal: Int
        let phase: Phase
        let channel: UUID?
        let exchange: UUID?
        let invocation: Invocation?
        let owner: UUID?
        let at: ContinuousClock.Instant
    }
    struct Snapshot: Sendable {
        let events: [Event]
        let overflow: Bool
        let invalid: Bool
        let activeChannels: Int
    }
    private struct State {
        var events: [Event] = []
        var channels: [ObjectIdentifier: UUID] = [:]
        var overflow = false
        var invalid = false
    }
    private let state = Mutex(State())
    private let capacity: Int
    init(capacity: Int = 32_768) { self.capacity = max(1, min(65_536, capacity)) }
    private func append(_ s: inout State, _ phase: Phase, _ channel: UUID?, _ exchange: UUID?,
                        _ invocation: Invocation?, _ owner: UUID?, _ at: ContinuousClock.Instant) {
        guard s.events.count < capacity else { s.overflow = true; return }
        s.events.append(.init(ordinal:s.events.count, phase:phase, channel:channel,
                              exchange:exchange, invocation:invocation, owner:owner, at:at))
    }
    func record(_ phase: Phase, channel: UUID? = nil, exchange: UUID? = nil,
                invocation: Invocation? = nil, owner: UUID? = nil,
                at: ContinuousClock.Instant = .now) {
        state.withLock { append(&$0,phase,channel,exchange,invocation,owner,at) }
    }
    func record(_ phase: Phase, scope: Scope?, owner: UUID? = nil) {
        guard let scope else { state.withLock { $0.invalid = true }; return }
        record(phase, channel:scope.channel, exchange:scope.exchange, owner:owner)
    }
    func accept(_ key: ObjectIdentifier) -> UUID? {
        state.withLock { s in
            guard s.channels[key] == nil, s.channels.count < capacity else { s.invalid = true; return nil }
            let id = UUID(); s.channels[key] = id
            append(&s,.channelAccepted,id,nil,nil,nil,.now)
            return id
        }
    }
    func release(_ key: ObjectIdentifier, id: UUID?, succeeded: Bool) {
        state.withLock { s in
            guard let id, s.channels[key] == id else { s.invalid = true; return }
            s.channels.removeValue(forKey:key)
            append(&s,succeeded ? .channelReleased : .channelCloseFailed,id,nil,nil,nil,.now)
        }
    }
    func identity(for key: ObjectIdentifier) -> UUID? { state.withLock { $0.channels[key] } }
    func invalidate() { state.withLock { $0.invalid = true } }
    func scope(_ key: ObjectIdentifier) -> Scope? {
        state.withLock { s in
            guard let channel = s.channels[key] else { s.invalid = true; return nil }
            return Scope(channel:channel,exchange:UUID())
        }
    }
    func bind(_ invocation: Invocation?, scope: Scope?) -> Binding? {
        guard let invocation, let scope else { state.withLock { $0.invalid = true }; return nil }
        return Binding(trace:self,scope:scope,invocation:invocation)
    }
    var snapshot: Snapshot { state.withLock { .init(events:$0.events,overflow:$0.overflow,invalid:$0.invalid,activeChannels:$0.channels.count) } }
}
