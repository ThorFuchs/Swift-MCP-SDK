// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization

/// A qualification-only custom-scheme callback target. The SDK's OAuth owner
/// still validates redirect, state, issuer and code. No credentials in errors.
struct CallbackTarget: Sendable {
    let scheme: String
    private let host: String?
    private let path: String

    init?(_ url: URL) {
        guard url.absoluteString.utf8.count <= 4096,
              let c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = c.scheme, scheme.utf8.count <= 128,
              scheme.contains("."), scheme == scheme.lowercased(),
              scheme.utf8.first.map({ (97...122).contains($0) }) == true,
              scheme.utf8.allSatisfy({ (97...122).contains($0) || (48...57).contains($0) || [43,45,46].contains($0) }),
              c.user == nil, c.password == nil, c.port == nil,
              c.percentEncodedQuery == nil, c.fragment == nil else { return nil }
        self.scheme = scheme; host = c.percentEncodedHost; path = c.percentEncodedPath
    }

    func accepts(_ url: URL) -> Bool {
        guard url.absoluteString.utf8.count <= 65_536,
              let c = URLComponents(url: url, resolvingAgainstBaseURL: false),
              c.scheme == scheme, c.user == nil, c.password == nil,
              c.port == nil, c.fragment == nil else { return false }
        let sameHost: Bool
        switch (host, c.percentEncodedHost) {
        case (nil, nil): sameHost = true
        case (let a?, let b?): sameHost = a.utf8.elementsEqual(b.utf8)
        default: sameHost = false
        }
        return sameHost && path.utf8.elementsEqual(c.percentEncodedPath.utf8)
    }
}

/// One outcome, one waiter, no UI work in the platform callback or cancellation
/// handler. The MainActor owner starts/cancels the actual browser session.
final class BrowserGate: Sendable {
    enum Outcome: Sendable, Equatable {
        case callback(URL), cancelled, timedOut, rejected, platformFailure, startFailed
    }
    private let elected = Mutex(false)
    private let pair = AsyncStream<Outcome>.makeStream(bufferingPolicy: .bufferingNewest(1))

    @discardableResult
    func resolve(_ outcome: Outcome) -> Bool {
        let won = elected.withLock { state in
            guard !state else { return false }
            state = true
            return true
        }
        if won { pair.continuation.yield(outcome); pair.continuation.finish() }
        return won
    }

    func wait(timeout: Duration) async -> Outcome {
        await withTaskCancellationHandler {
            await withTaskGroup(of: Void.self, returning: Outcome.self) { group in
                group.addTask {
                    do { try await Task.sleep(for: timeout) }
                    catch { return }
                    self.resolve(.timedOut)
                }
                var iterator = pair.stream.makeAsyncIterator()
                let result = await iterator.next() ?? .cancelled
                group.cancelAll()
                return result
            }
        } onCancel: { self.resolve(.cancelled) }
    }
}
