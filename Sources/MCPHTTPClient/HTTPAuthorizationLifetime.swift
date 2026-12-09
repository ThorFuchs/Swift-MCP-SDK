// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization

/// Explicit local revocation only. An opaque generation is not a principal,
/// granted scope, token identity or proof of unchanged effective authority.
/// One OAuth owner shares this object with transport bindings; no credentials
/// are stored here. Existing bindings never advance to the next generation.
package final class HTTPAuthorizationLifetime: Sendable {
    private let generation = Mutex(UUID())

    package init() {}

    package var current: UUID { generation.withLock { $0 } }

    package func invalidate() {
        generation.withLock { $0 = UUID() }
    }

    package func bind() -> Binding { Binding(owner: self, generation: current) }

    package struct Binding: Sendable {
        private let owner: HTTPAuthorizationLifetime
        private let generation: UUID

        fileprivate init(owner: HTTPAuthorizationLifetime, generation: UUID) {
            self.owner = owner; self.generation = generation
        }

        package func check() throws {
            guard owner.current == generation else { throw CancellationError() }
        }
    }
}

/// A built-in authorizer may expose its explicit local revocation lifetime.
/// No requirement is added to the public HTTPClientAuthorizing protocol.
package protocol HTTPAuthorizationLifetimeReporting: Sendable {
    var authorizationLifetime: HTTPAuthorizationLifetime { get }
}
