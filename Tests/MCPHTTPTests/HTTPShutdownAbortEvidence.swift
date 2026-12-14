// SPDX-License-Identifier: Apache-2.0
#if DEBUG && os(Linux)
import Foundation
#if !OWNER_ABORT_ISOLATED
@testable import MCPHTTP
#endif

// A shutdown drain expiry is not a per-write watchdog expiry. Preserve the
// observed callback state and prove actual closure separately. Never manufacture
// channelInactive or change the existing C2 predicate.
enum HTTPShutdownAbortEvidence {
    struct Witness: Sendable {
        let id: UUID
        let channel: UUID
        let first: ContinuousClock.Instant
        let last: ContinuousClock.Instant
        let qualified: ContinuousClock.Instant
        let terminal: ContinuousClock.Instant
        let continuity: String
        let inactive: ContinuousClock.Instant?
        let samples: Int
        let breaks: Int
        let epoch: Int
    }
    struct Phase: Sendable {
        let name: String
        let count: Int?
        let at: ContinuousClock.Instant
    }
    static func preDrainJoined(_ snapshot: HTTPWriteTrace.Snapshot) -> Bool {
        let events = snapshot.events
        let required: [HTTPWriteTrace.Phase] = [.channelReleased,.childrenJoined,.ownerRemoved,
            .exchangeExited,.connectionReleased,.stopWatcherReleased]
        return !snapshot.invalid && !snapshot.overflow && snapshot.activeChannels == 0 &&
            required.allSatisfy { phase in events.filter { $0.phase == phase }.count == 1 }
    }
    static func errors(_ w: Witness, blockedID: UUID, stop: ContinuousClock.Instant,
                       budget: Duration, phases: [Phase], snapshot: HTTPWriteTrace.Snapshot) -> [String] {
        var errors: [String] = []
        func need(_ ok: Bool,_ reason: String) { if !ok { errors.append(reason) } }
        func journal(_ name: String) -> Phase? {
            let rows = phases.filter { $0.name == name }
            need(rows.count == 1,"journal_"+name)
            return rows.count == 1 ? rows[0] : nil
        }
        need(w.id == blockedID && w.samples >= 2 && w.breaks == 0 && w.epoch > 0,"physical_identity_or_epoch")
        need(w.first <= w.qualified && w.qualified <= w.last && w.last <= w.terminal &&
             w.first.duration(to:w.last) >= .milliseconds(20) && w.qualified <= stop,"physical_interval")
        switch w.continuity {
        case "active": need(w.inactive == nil,"invented_inactive")
        case "channelInactive":
            if let inactive = w.inactive { need(w.last <= inactive && inactive <= w.terminal,"inactive_order") }
            else { need(false,"missing_inactive") }
        default: need(false,"disqualified_continuity")
        }
        let stopReturn = journal("requests.stop.return"), drainStart = journal("requests.drain.start")
        let expired = journal("requests.drain.expired"), drainEnd = journal("requests.drain.end")
        let close = journal("channels.closeAll.enter")
        need(!phases.contains { $0.name == "requests.drain.completed" },"competing_graceful_election")
        if let stopReturn, let drainStart, let expired, let drainEnd, let close {
            // stop.return precedes construction of the absolute deadline.
            need(stop <= stopReturn.at && stopReturn.at <= drainStart.at && drainStart.at <= expired.at &&
                 expired.at <= drainEnd.at && drainEnd.at <= close.at && close.at <= w.terminal,"shutdown_order")
            need(stopReturn.at.duration(to:expired.at) >= budget,"early_hard_deadline")
            need(drainStart.count == 1 && expired.count == 1 && drainEnd.count == 1,"owner_not_active_at_expiry")
            if let inactive = w.inactive { need(close.at <= inactive,"inactive_before_shutdown_close") }
        }
        need(preDrainJoined(snapshot),"closure_not_joined")
        let es = snapshot.events
        func one(_ rows: [HTTPWriteTrace.Event],_ phase: HTTPWriteTrace.Phase) -> HTTPWriteTrace.Event? {
            let found = rows.filter { $0.phase == phase }
            need(found.count == 1,"trace_"+phase.rawValue)
            return found.count == 1 ? found[0] : nil
        }
        need(es.enumerated().allSatisfy { $0.offset == $0.element.ordinal },"record_ordinals")
        let bound = es.filter { $0.invocation?.id == w.id }
        need(!bound.isEmpty && bound.allSatisfy { $0.invocation?.kind == .body && $0.channel == w.channel },"wrong_bound_writer")
        let exchanges = Set(bound.compactMap(\.exchange))
        guard exchanges.count == 1, let exchange = exchanges.first,
              bound.allSatisfy({ $0.exchange == exchange }) else { return errors + ["mixed_exchange"] }
        let own = es.filter { $0.exchange == exchange }
        let armed = one(bound,.armed), entered = one(bound,.callbackEntered), threw = one(bound,.callbackThrew)
        let abort = one(bound,.aborted)
        let accepted = one(es,.channelAccepted), released = one(es,.channelReleased)
        let start = one(own,.exchangeEntered), taken = one(own,.senderTaken), end = one(own,.exchangeExited)
        let attached = one(own,.ownerAttached), removed = one(own,.ownerRemoved)
        let producer = one(own,.producerExited), monitor = one(own,.monitorExited), joined = one(own,.childrenJoined)
        let connection = one(es,.connectionEntered), connEnd = one(es,.connectionReleased), watcher = one(es,.stopWatcherReleased)
        need(!es.contains { e in e.invocation?.kind == .finish || [.expired,.deadlineCloseRequested,.timeoutHookReturned,.channelCloseFailed,.testPeerClose].contains(e.phase) },"competing_writer_expiry_finish_or_peer_close")
        need(!bound.contains { [.completed,.cancelled,.callbackReturned].contains($0.phase) },"competing_writer_terminal")
        if let close {
            need(!es.contains { [.otherCloseRequested,.cancellationCloseRequested].contains($0.phase) && $0.at < close.at },"competing_earlier_close")
        }
        if let armed, let entered, let threw, let abort, let accepted, let released, let close {
            need(accepted.channel == w.channel && released.channel == w.channel,"physical_channel_identity")
            need(accepted.at <= armed.at && armed.at <= entered.at && entered.at <= w.first &&
                 threw.at == w.terminal && close.at <= threw.at && close.at <= abort.at && close.at <= released.at,"source_abort_order")
        }
        if let start, let taken, let end, let attached, let removed, let producer, let monitor, let joined, let threw, let abort {
            need(attached.owner != nil && attached.owner == removed.owner,"request_owner_identity")
            need(start.at <= attached.at && start.at <= taken.at && attached.at <= removed.at &&
                 producer.at <= joined.at && monitor.at <= joined.at && threw.at <= joined.at && abort.at <= joined.at &&
                 joined.at <= removed.at && removed.at <= end.at,"request_join_order")
        }
        if let connection, let connEnd, let watcher, let end {
            need(connection.owner != nil && connection.owner == connEnd.owner && connEnd.owner == watcher.owner &&
                 connection.at <= connEnd.at && end.at <= connEnd.at && connEnd.at <= watcher.at,"connection_join_identity_order")
        }
        return errors
    }
    static func dump(_ w: Witness, stop: ContinuousClock.Instant, phases: [Phase], origin: ContinuousClock.Instant) {
        func us(_ at: ContinuousClock.Instant) -> Int64 {
            let c = origin.duration(to:at).components
            return c.seconds*1_000_000 + c.attoseconds/1_000_000_000_000
        }
        let inactive = w.inactive.map { String(us($0)) } ?? "none"
        print("HTTP_OWNER_ABORT_WITNESS id=\(w.id) channel=\(w.channel) firstUs=\(us(w.first)) lastUs=\(us(w.last)) qualifiedUs=\(us(w.qualified)) terminalUs=\(us(w.terminal)) stopUs=\(us(stop)) continuity=\(w.continuity) inactiveUs=\(inactive) samples=\(w.samples) breaks=\(w.breaks) epoch=\(w.epoch)")
        for phase in phases {
            print("HTTP_OWNER_ABORT_PHASE name=\(phase.name) count=\(phase.count.map(String.init) ?? "none") us=\(us(phase.at))")
        }
    }
}
#endif
