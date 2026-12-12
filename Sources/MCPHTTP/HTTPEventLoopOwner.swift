// SPDX-License-Identifier: Apache-2.0
import NIOCore
import NIOPosix
#if os(iOS) || os(macOS)
import NIOTransportServices
#endif

/// Owns the mobile group for one listener lifetime. The POSIX singleton is shared.
struct HTTPEventLoopOwner: Sendable {
    let group: any EventLoopGroup
    let isOwned: Bool
    #if DEBUG
    private let afterOwnedShutdownForTest: (@Sendable () throws -> Void)?
    #endif

    init() {
        #if DEBUG
        afterOwnedShutdownForTest = nil
        #endif
        #if os(iOS)
        group = NIOTSEventLoopGroup(loopCount: 1)
        isOwned = true
        #else
        group = MultiThreadedEventLoopGroup.singleton
        isOwned = false
        #endif
    }

    #if os(macOS) || os(iOS)
    /// A separately owned NIOTS group for exercising the actual listener path.
    #if DEBUG
    init(testingTransportServices: Void, afterOwnedShutdownForTest:(@Sendable () throws -> Void)? = nil) {
        group = NIOTSEventLoopGroup(loopCount: 1)
        isOwned = true; self.afterOwnedShutdownForTest = afterOwnedShutdownForTest
    }
    #else
    init(testingTransportServices: Void) {
        group = NIOTSEventLoopGroup(loopCount: 1)
        isOwned = true
    }
    #endif
    #endif

    /// Call only after the listener and every accepted child have joined.
    func shutdown() async throws {
        if isOwned {
            try await group.shutdownGracefully()
            #if DEBUG
            try afterOwnedShutdownForTest?()
            #endif
        }
    }
}

/// Preserve both failures if listener teardown and owned-group shutdown fail.
struct HTTPEventLoopCleanupFailure: Error {
    let operationError: any Error
    let shutdownError: any Error
}
