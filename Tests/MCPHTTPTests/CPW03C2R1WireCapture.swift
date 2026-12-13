// SPDX-License-Identifier: Apache-2.0
#if DEBUG && os(Linux)
import Foundation
import Glibc

/// Test-only bounded receive. Never changes the socket's mode, buffer or
/// production deadlines. All received bytes survive every terminal condition.
struct CPW03C2R1WireCapture: Sendable {
    enum Terminal: String, Sendable { case eof, reset, timeout, limit, error }
    let bytes: Data
    let terminal: Terminal
    let errorNumber: Int32
    let elapsedUs: Int64

    // Qualification permits a separately identified abort only once the exact
    // SDK-owned deadline/close/throw/drain witness is already established.
    // The operator's independent prefix review is a separate mandatory gate.
    var admissibleTerminal: Bool {
        elapsedUs >= 0 && elapsedUs <= 3_000_000 && !bytes.isEmpty && ((terminal == .eof && errorNumber == 0) ||
            (terminal == .reset && errorNumber == ECONNRESET))
    }

    static func read(_ fd: Int32, maximum: Int = 1_048_576,
                     budget: Duration = .seconds(3)) -> Self {
        let start = ContinuousClock.now
        let deadline = start.advanced(by:budget)
        var data = Data(), buffer = [UInt8](repeating:0,count:4096)
        func result(_ terminal: Terminal, _ errorNumber: Int32 = 0) -> Self {
            let c = start.duration(to:.now).components
            return .init(bytes:data,terminal:terminal,errorNumber:errorNumber,
                         elapsedUs:c.seconds * 1_000_000 + c.attoseconds / 1_000_000_000_000)
        }
        guard fd >= 0, maximum > 0, maximum <= 1_048_576,
              budget > .zero, budget <= .seconds(3) else { return result(.error,EINVAL) }
        while data.count < maximum {
            let remaining = ContinuousClock.now.duration(to:deadline)
            guard remaining > .zero else { return result(.timeout,ETIMEDOUT) }
            let c = remaining.components
            let ms = max(1, min(3000, c.seconds * 1000 + (c.attoseconds + 999_999_999_999_999) / 1_000_000_000_000_000))
            var p = pollfd(fd:fd,events:Int16(POLLIN),revents:0)
            let ready = Glibc.poll(&p,1,Int32(ms))
            if ready == 0 { continue }
            if ready < 0 {
                let error = errno
                if error == EINTR { continue }
                return result(.error,error)
            }
            guard ContinuousClock.now < deadline else { return result(.timeout,ETIMEDOUT) }
            if p.revents & Int16(POLLNVAL) != 0 { return result(.error,EBADF) }
            // POLLHUP/POLLERR do not establish EOF/reset. Drain queued bytes
            // and obtain the real recv terminal. Nonblocking per-call only.
            let count = Glibc.recv(fd,&buffer,min(buffer.count,maximum-data.count),Int32(MSG_DONTWAIT))
            if count == 0 { return result(.eof) }
            if count < 0 {
                let error = errno
                if error == EINTR || error == EAGAIN || error == EWOULDBLOCK { continue }
                if error == ECONNRESET { return result(.reset,error) }
                return result(.error,error)
            }
            data.append(contentsOf:buffer.prefix(count))
        }
        return result(.limit)
    }
}
#endif
