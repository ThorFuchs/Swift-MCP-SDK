// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization

/// One local authority lifetime. Tickets contain no credentials or inferred
/// principal. A full credential transition may continue bootstrap only before
/// any application response has been admitted. A sealed binding never advances.
package final class HTTPAuthorizationLifetime: Sendable {
    private struct State {
        var generation = UUID()
        var credentialEpoch = UUID()
        var sealed = false
        var transition: UUID?
    }
    private let state = Mutex(State())

    package init() {}
    package var current: UUID { state.withLock { $0.generation } }

    package func invalidate() {
        state.withLock { $0 = State() }
    }

    /// Retire established authority before the potentially suspended transition.
    /// Before bootstrap seals, preserve the binding but invalidate old attempts.
    package func beginCredentialChange() -> UUID {
        state.withLock {
            precondition($0.transition == nil)
            if $0.sealed { $0.generation = UUID(); $0.sealed = false }
            $0.credentialEpoch = UUID()
            let ticket = UUID()
            $0.transition = ticket
            return ticket
        }
    }

    package func finishCredentialChange(_ ticket: UUID) {
        state.withLock {
            if $0.transition == ticket { $0.transition = nil }
        }
    }

    package func bind() -> Binding { Binding(owner: self, generation: current) }

    package struct Binding: Sendable {
        private let owner: HTTPAuthorizationLifetime
        private let generation: UUID

        fileprivate init(owner: HTTPAuthorizationLifetime, generation: UUID) {
            self.owner = owner; self.generation = generation
        }

        package func check() throws {
            try owner.state.withLock {
                guard $0.generation == generation, $0.transition == nil else { throw CancellationError() }
            }
        }

        package func attempt() throws -> Attempt {
            try owner.state.withLock {
                guard $0.generation == generation, $0.transition == nil else { throw CancellationError() }
                return Attempt(owner: owner, generation: generation, credentialEpoch: $0.credentialEpoch)
            }
        }
    }

    package struct Attempt: Sendable {
        private let owner: HTTPAuthorizationLifetime
        private let generation: UUID
        private let credentialEpoch: UUID

        fileprivate init(owner: HTTPAuthorizationLifetime, generation: UUID, credentialEpoch: UUID) {
            self.owner = owner; self.generation = generation; self.credentialEpoch = credentialEpoch
        }

        package func check() throws {
            try owner.state.withLock {
                guard $0.generation == generation, $0.credentialEpoch == credentialEpoch,
                      $0.transition == nil else { throw CancellationError() }
            }
        }

        /// Linearize establishment before an application receiver can observe
        /// any response, including an anonymous response or an SSE prefix.
        package func admitResponse() throws {
            try owner.state.withLock {
                guard $0.generation == generation, $0.credentialEpoch == credentialEpoch,
                      $0.transition == nil else { throw CancellationError() }
                $0.sealed = true
            }
        }
    }
}

/// A built-in authorizer may report explicit local retirement. Public custom
/// authorizers retain the host-owned stable-context contract.
package protocol HTTPAuthorizationLifetimeReporting: Sendable {
    var authorizationLifetime: HTTPAuthorizationLifetime { get }
}

/// Obtain the credentials and their attempt ticket in the same actor turn.
/// A transport must not sample a new epoch after receiving old headers.
package struct HTTPBoundAuthorizationHeaders: Sendable {
    package let headers: [(name: String, value: String)]
    package let attempt: HTTPAuthorizationLifetime.Attempt
    package init(headers: [(name: String, value: String)], attempt: HTTPAuthorizationLifetime.Attempt) {
        self.headers = headers; self.attempt = attempt
    }
}

package protocol HTTPAuthorizationStamped: HTTPAuthorizationLifetimeReporting {
    func boundAuthorizationHeaders(for endpoint: URL, binding: HTTPAuthorizationLifetime.Binding) async throws -> HTTPBoundAuthorizationHeaders
    func boundHandleChallenge(_ challenge: HTTPAuthorizationChallenge, attempt: HTTPAuthorizationLifetime.Attempt) async throws -> Bool
}
