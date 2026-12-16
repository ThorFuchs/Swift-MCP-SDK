// SPDX-License-Identifier: Apache-2.0
#if DEBUG && os(Linux)
import Glibc
import Foundation

/// R2 pilot only. Never fabricates a non-writable channel. The real NIO queue
/// must contain bytes and the preceding exchange must already have returned.
struct CPW03C2R2Pressure: Sendable {
    enum Strategy: String, Sendable { case direct, boundary }
    static let minimumBacklog = 4_096
    static let originalHigh = 16_384
    static let maximumPrefill = 512
    static let expandedWindow: Int32 = 131_072
    struct State: Sendable, Equatable {
        let active: Bool
        let writable: Bool
        let queued: Int
        let entered: Int
        let returned: Int
        let pending: Int
        let threw: Int
        let invalid: Int
        func quiescent(sent: Int) -> Bool {
            active && writable && sent > 0 && sent < CPW03C2R2Pressure.maximumPrefill &&
            entered == sent && returned == sent && pending == 0 && threw == 0 && invalid == 0 &&
            queued >= 0 && queued <= CPW03C2R2Pressure.originalHigh
        }
        func eligible(sent: Int, unread: Int32) -> Bool {
            quiescent(sent:sent) && queued >= CPW03C2R2Pressure.minimumBacklog &&
            queued < CPW03C2R2Pressure.originalHigh && unread > 0
        }
    }
    struct Mark: Sendable, Equatable { let low: Int; let high: Int }
    static func mark(_ state: State, sent: Int, unread: Int32) -> Mark? {
        guard state.eligible(sent:sent,unread:unread) else { return nil }
        // Never set the high mark at or below existing queued bytes. The next
        // genuine socket write must cross the threshold; no forced flag change.
        return .init(low:max(1,state.queued/2),high:state.queued+1)
    }
    struct TCP: Sendable {
        let receive: Int32
        let unread: Int32
        let state: UInt8
        let unacked: UInt32
        let rcvSpace: UInt32
        let rtt: UInt32
        let valid: Bool
        var fields: String {
            "receive=\(receive) unread=\(unread) tcpState=\(state) unacked=\(unacked) rcvSpace=\(rcvSpace) rttUs=\(rtt) valid=\(valid)"
        }
        static func sample(_ fd: Int32) -> Self {
            var receive: Int32 = -1, unread: Int32 = -1
            var length = socklen_t(MemoryLayout<Int32>.size)
            let a = Glibc.getsockopt(fd,SOL_SOCKET,SO_RCVBUF,&receive,&length)
            let b = Glibc.ioctl(fd,UInt(FIONREAD),&unread)
            var info = tcp_info()
            var infoLength = socklen_t(MemoryLayout<tcp_info>.size)
            let c = Glibc.getsockopt(fd,Int32(IPPROTO_TCP),TCP_INFO,&info,&infoLength)
            return .init(receive:receive,unread:unread,state:info.tcpi_state,
                         unacked:info.tcpi_unacked,rcvSpace:info.tcpi_rcv_space,rtt:info.tcpi_rtt,
                         valid:a == 0 && b == 0 && c == 0 && length == socklen_t(MemoryLayout<Int32>.size) && infoLength >= socklen_t(MemoryLayout<tcp_info>.size) && receive > 0 && unread >= 0)
        }
    }
    struct Drain: Sendable {
        let before: TCP
        let after: TCP
        let requested: Bool
        let errorNumber: Int32
        var valid: Bool {
            before.valid && after.valid && errorNumber == 0 &&
            (requested ? after.receive > before.receive && after.receive >= 65_536 : after.receive == before.receive)
        }
        // Deliberately separate gate and syscall. Calling this with a false
        // closure gate cannot change the real socket or consume any bytes.
        static func configure(_ fd: Int32, expand: Bool, closureVerified: Bool) -> Self {
            let before = TCP.sample(fd)
            guard closureVerified && before.valid else {
                return .init(before:before,after:before,requested:expand,errorNumber:EPERM)
            }
            var size = CPW03C2R2Pressure.expandedWindow
            var error: Int32 = 0
            if expand && Glibc.setsockopt(fd,SOL_SOCKET,SO_RCVBUF,&size,socklen_t(MemoryLayout<Int32>.size)) != 0 { error = errno }
            return .init(before:before,after:TCP.sample(fd),requested:expand,errorNumber:error)
        }
    }
}
#endif
