// SPDX-License-Identifier: Apache-2.0
import Foundation
#if !C2_ISOLATED
@testable import MCPHTTP
#endif

// Qualification-only classifier. Never used to elect, schedule or close anything.
// Partial order is checked by source instants, not concurrent delivery ordering.
enum CPW03C2EvidenceChecks {
    typealias Event = HTTPWriteTrace.Event
    typealias Phase = HTTPWriteTrace.Phase
    struct Witness: Sendable {
        let invocation: HTTPWriteTrace.Invocation
        let channel: UUID
        let first: ContinuousClock.Instant
        let last: ContinuousClock.Instant
        let qualified: ContinuousClock.Instant
        let inactive: ContinuousClock.Instant
        let terminal: ContinuousClock.Instant
        let samples: Int
        let breaks: Int
        let epoch: Int
    }
    static func target(_ snapshot: HTTPWriteTrace.Snapshot, _ w: Witness,
                       budget: Duration, final: Bool) -> [String] {
        var errors: [String] = []
        func need(_ ok: Bool, _ why: String) { if !ok { errors.append(why) } }
        need(!snapshot.overflow && !snapshot.invalid,"recorder_invalid_or_overflow")
        let records = snapshot.events
        let bound = records.filter { $0.invocation?.id == w.invocation.id }
        need(!bound.isEmpty && bound.allSatisfy { $0.invocation == w.invocation && $0.channel == w.channel },"wrong_invocation_kind_channel")
        let exchanges = Set(bound.compactMap(\.exchange))
        guard exchanges.count == 1, let exchange = exchanges.first,
              bound.allSatisfy({ $0.exchange == exchange }) else { return errors + ["missing_or_mixed_exchange"] }
        let own = records.filter { $0.exchange == exchange }
        func one(_ events: [Event], _ phase: Phase) -> Event? {
            let found = events.filter { $0.phase == phase }
            need(found.count == 1,"expected_one_\(phase.rawValue)")
            return found.count == 1 ? found[0] : nil
        }
        let armed = one(bound,.armed), entered = one(bound,.callbackEntered), won = one(bound,.expired)
        let close = one(bound,.deadlineCloseRequested), threw = one(bound,.callbackThrew), timeout = one(bound,.timeoutHookReturned)
        let physical = records.filter { $0.channel == w.channel && $0.exchange == nil }
        let accepted = one(physical,.channelAccepted), released = one(physical,.channelReleased)
        need(bound.allSatisfy { ![.completed,.cancelled,.aborted,.callbackReturned,.cancellationCloseRequested,.otherCloseRequested,.sdkReturned].contains($0.phase) },"competing_election_or_terminal")
        need(w.samples >= 2 && w.breaks == 0 && w.epoch > 0 && w.first.duration(to:w.last) >= .milliseconds(20),"physical_overlap_not_retained")
        need(w.first <= w.qualified && w.qualified <= w.last && w.last <= w.inactive && w.inactive <= w.terminal,"physical_interval_order")
        if let armed, let entered, let won, let close, let threw, let timeout, let accepted, let released {
            need(accepted.at <= armed.at && armed.at <= entered.at && entered.at <= w.first,"entry_order")
            need(armed.at.duration(to:won.at) >= budget,"early_deadline")
            need(w.qualified <= won.at && won.at <= close.at && close.at <= w.inactive,"deadline_not_in_retained_epoch")
            need(close.at <= threw.at && threw.at == w.terminal && close.at <= timeout.at && close.at <= released.at,"wrong_terminal_close_or_timeout_order")
            need(!records.contains { $0.channel == w.channel && [.otherCloseRequested,.cancellationCloseRequested].contains($0.phase) && $0.at <= close.at },"competing_source_close")
            let otherExpiry = records.filter { $0.channel == w.channel && $0.phase == .expired && $0.invocation?.id != w.invocation.id }
            need(otherExpiry.isEmpty,"another_timeout_on_channel")
        }
        do {
            let begin = one(own,.exchangeEntered), taken = one(own,.senderTaken), end = one(own,.exchangeExited)
            if let begin, let taken, let entered, let end, let threw {
                need(begin.at <= taken.at && taken.at <= entered.at && threw.at <= end.at,"exchange_sender_order")
                need(bound.allSatisfy { $0.at <= end.at },"late_invocation_after_exchange")
            }
            let attached = own.filter { $0.phase == .ownerAttached }, removed = own.filter { $0.phase == .ownerRemoved }
            let hasChildren = w.invocation.kind != .staticResponse
            need(attached.count == removed.count && attached.count <= 1 && (!hasChildren || attached.count == 1),"owner_inventory")
            if let a = attached.first, let r = removed.first, let end {
                need(a.owner != nil && a.owner == r.owner && a.at <= r.at && r.at <= end.at,"request_owner_identity_or_order")
            }
            if hasChildren {
                let pe = one(own,.producerEntered), px = one(own,.producerExited)
                let me = one(own,.monitorEntered), mx = one(own,.monitorExited), join = one(own,.childrenJoined)
                if let pe, let px, let me, let mx, let join, let r = removed.first, let threw {
                    need(pe.at <= px.at && me.at <= mx.at && px.at <= join.at && mx.at <= join.at && threw.at <= join.at && join.at <= r.at,"child_join_order")
                }
            } else {
                need(own.allSatisfy { ![.producerEntered,.producerExited,.monitorEntered,.monitorExited,.childrenJoined].contains($0.phase) },"invented_static_children")
            }
            if w.invocation.kind == .head || w.invocation.kind == .staticResponse {
                let join = one(bound,.watchdogJoined), sdk = one(bound,.sdkThrew)
                if let join, let sdk, let threw, let timeout, let end {
                    need(threw.at <= join.at && timeout.at <= join.at && join.at <= sdk.at && sdk.at <= end.at,"watchdog_join_order")
                }
            } else { need(bound.allSatisfy { ![.watchdogJoined,.sdkThrew].contains($0.phase) },"invented_stream_watchdog") }
            if final {
                let peer = one(physical,.testPeerClose), recovery = one(records,.testRecovery)
                if let peer, let close, let threw, let released, let timeout, let recovery, let end {
                    need(close.at <= peer.at && threw.at <= peer.at && released.at <= peer.at && timeout.at <= peer.at && end.at <= peer.at && peer.at <= recovery.at,"peer_or_recovery_order")
                    let firstConnection = records.filter { $0.phase == .connectionEntered && $0.at <= peer.at }
                    let firstRelease = records.filter { $0.phase == .connectionReleased && $0.at <= peer.at }
                    let firstWatch = records.filter { $0.phase == .stopWatcherReleased && $0.at <= peer.at }
                    need(firstConnection.count == 1 && firstRelease.count == 1 && firstWatch.count == 1 && firstConnection.first?.owner != nil && firstConnection.first?.owner == firstRelease.first?.owner && firstRelease.first?.owner == firstWatch.first?.owner,"first_connection_not_joined_before_peer_close")
                }
            } else {
                need(snapshot.activeChannels == 0 && !records.contains { $0.phase == .testPeerClose || $0.phase == .testRecovery },"not_preclose_or_channel_still_live")
                let c = records.filter { $0.phase == .connectionEntered }, r = records.filter { $0.phase == .connectionReleased }, v = records.filter { $0.phase == .stopWatcherReleased }
                need(c.count == 1 && r.count == 1 && v.count == 1 && c.first?.owner != nil && c.first?.owner == r.first?.owner && r.first?.owner == v.first?.owner,"first_connection_not_joined")
            }
        }
        return errors
    }

    static func joined(_ snapshot: HTTPWriteTrace.Snapshot) -> [String] {
        var errors: [String] = []
        func need(_ ok: Bool, _ why: String) { if !ok { errors.append(why) } }
        let events = snapshot.events
        need(!snapshot.overflow && !snapshot.invalid && snapshot.activeChannels == 0,"recorder_or_live_channels")
        need(events.enumerated().allSatisfy { $0.offset == $0.element.ordinal },"record_ordinals")
        let run = events.filter { $0.phase == .listenerJoined }
        need(run.count == 1 && events.last?.phase == .listenerJoined,"missing_join_or_late_record")
        func ids(_ phase: Phase, _ field: (Event) -> UUID?) -> [UUID] {
            let selected = events.filter { $0.phase == phase }
            let values = selected.compactMap(field)
            need(values.count == selected.count && Set(values).count == values.count,"invalid_inventory_\(phase.rawValue)")
            return values
        }
        let accepted = Set(ids(.channelAccepted,{ $0.channel })), released = Set(ids(.channelReleased,{ $0.channel }))
        need(accepted.count == 2 && accepted == released && !events.contains { $0.phase == .channelCloseFailed },"physical_channel_inventory")
        let connections = Set(ids(.connectionEntered,{ $0.owner }))
        need(connections.count == 2 && connections == Set(ids(.connectionReleased,{ $0.owner })) && connections == Set(ids(.stopWatcherReleased,{ $0.owner })),"logical_connection_inventory")
        let entered = Set(ids(.exchangeEntered,{ $0.exchange })), exited = Set(ids(.exchangeExited,{ $0.exchange }))
        need(!entered.isEmpty && entered == exited,"exchange_inventory")
        let allInvocations = Dictionary(grouping:events.filter { $0.invocation != nil }, by:{$0.invocation!.id})
        need(allInvocations.values.allSatisfy { rows in
            Set(rows.compactMap(\.channel)).count == 1 && Set(rows.compactMap(\.exchange)).count == 1 && rows.allSatisfy { $0.channel != nil && $0.exchange != nil }
        },"invocation_reused_across_scope")
        let own = Dictionary(grouping: events.filter { $0.exchange != nil }, by: { $0.exchange! })
        for (id, rows) in own {
            need(entered.contains(id) && Set(rows.compactMap(\.channel)).count == 1,"mixed_or_unknown_exchange")
            guard let start = rows.first(where: { $0.phase == .exchangeEntered }), let end = rows.first(where: { $0.phase == .exchangeExited }) else { errors.append("missing_exchange_bounds"); continue }
            need(rows.allSatisfy { $0.at >= start.at && $0.at <= end.at },"event_outside_exchange")
            let takes = rows.filter { $0.phase == .senderTaken }
            let callback = rows.filter { $0.phase == .callbackEntered }
            need(takes.count <= 1 && (callback.isEmpty || takes.count == 1),"second_sender_take_or_unbound_writer")
            let invocations = Dictionary(grouping:rows.filter { $0.invocation != nil }, by:{$0.invocation!.id})
            for (_, group) in invocations {
                let phases = group.map(\.phase)
                let wins = phases.filter { [.completed,.expired,.cancelled,.aborted].contains($0) }
                let terminals = phases.filter { [.callbackReturned,.callbackThrew].contains($0) }
                need(Set(group.compactMap { $0.invocation?.kind.rawValue }).count == 1 && phases.filter{$0 == .armed}.count == 1 && phases.filter{$0 == .callbackEntered}.count == 1 && wins.count == 1 && terminals.count == 1,"invocation_election_or_terminal_inventory")
            }
        }
        let owners = Set(ids(.ownerAttached,{ $0.owner }))
        need(owners == Set(ids(.ownerRemoved,{ $0.owner })),"request_owner_inventory")
        return errors
    }

    static func microseconds(_ origin: ContinuousClock.Instant, _ value: ContinuousClock.Instant) -> Int64 {
        let c = origin.duration(to:value).components
        return c.seconds * 1_000_000 + c.attoseconds / 1_000_000_000_000
    }
    static func dump(_ snapshot: HTTPWriteTrace.Snapshot, witness: Witness?) {
        guard let origin = snapshot.events.first?.at else { print("CPW03_C2_TRACE_EMPTY"); return }
        if let w = witness {
            print("CPW03_C2_WITNESS kind=\(w.invocation.kind.rawValue) id=\(w.invocation.id) channel=\(w.channel) firstUs=\(microseconds(origin,w.first)) lastUs=\(microseconds(origin,w.last)) qualifiedUs=\(microseconds(origin,w.qualified)) inactiveUs=\(microseconds(origin,w.inactive)) terminalUs=\(microseconds(origin,w.terminal)) samples=\(w.samples) breaks=\(w.breaks) epoch=\(w.epoch)")
        }
        for e in snapshot.events {
            print("CPW03_C2_TRACE ordinal=\(e.ordinal) phase=\(e.phase.rawValue) channel=\(e.channel?.uuidString ?? "none") exchange=\(e.exchange?.uuidString ?? "none") id=\(e.invocation?.id.uuidString ?? "none") kind=\(e.invocation?.kind.rawValue ?? "none") owner=\(e.owner?.uuidString ?? "none") us=\(microseconds(origin,e.at))")
        }
        print("CPW03_C2_TRACE_END count=\(snapshot.events.count) overflow=\(snapshot.overflow) invalid=\(snapshot.invalid) activeChannels=\(snapshot.activeChannels)")
    }
}
