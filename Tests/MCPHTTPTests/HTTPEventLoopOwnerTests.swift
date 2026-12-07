// SPDX-License-Identifier: Apache-2.0
import Testing
import NIOCore
import NIOPosix
@testable import MCPHTTP
#if os(iOS)
import NIOTransportServices
#endif

@Suite struct HTTPEventLoopOwnerTests {
    @Test func selectsThePlatformGroupAndRespectsOwnership() async throws {
        let owner = HTTPEventLoopOwner()
        #if os(iOS)
        #expect(owner.isOwned)
        #expect(owner.group is NIOTSEventLoopGroup)
        // Hummingbird 2.29.0 uses this same validating initializer to choose NIOTS.
        #expect(NIOTSListenerBootstrap(validatingGroup:owner.group) != nil)
        try await owner.shutdown()
        #else
        #expect(!owner.isOwned)
        #expect(owner.group === MultiThreadedEventLoopGroup.singleton)
        try await owner.shutdown()
        // Shutdown of a borrowed group must be a no-op.
        let value = try await owner.group.next().submit { 42 }.get()
        #expect(value == 42)
        #endif
    }
}
