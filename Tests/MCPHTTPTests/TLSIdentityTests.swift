// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import MCPHTTP

@Suite struct TLSIdentityTests {
    @Test func validatesPEMAndRejectsMismatchedKeyBeforeListening() throws {
        let certURL = try #require(Bundle.module.url(forResource:"test-cert",withExtension:"pem",subdirectory:"Resources"))
        let keyURL = try #require(Bundle.module.url(forResource:"test-key",withExtension:"pem",subdirectory:"Resources"))
        // This is a throwaway test key; its public key differs from the fixture certificate.
        let otherURL = try #require(Bundle.module.url(forResource:"test-mismatched-key",withExtension:"pem",subdirectory:"Resources"))
        let cert = try Data(contentsOf:certURL), key = try Data(contentsOf:keyURL), other = try Data(contentsOf:otherURL)
        _ = try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:key)
        #expect(throws:HTTPServerTLSIdentity.Failure.invalidSize) { try HTTPServerTLSIdentity(pemCertificateChain:Data(),pemPrivateKey:key) }
        #expect(throws:HTTPServerTLSIdentity.Failure.invalidSize) { try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:Data(repeating:1,count:65_537)) }
        #expect(throws:HTTPServerTLSIdentity.Failure.invalidCertificateChain) { try HTTPServerTLSIdentity(pemCertificateChain:Data("bad".utf8),pemPrivateKey:key) }
        #expect(throws:HTTPServerTLSIdentity.Failure.invalidPrivateKey) { try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:Data("bad".utf8)) }
        #expect(throws:HTTPServerTLSIdentity.Failure.invalidCertificateChain) { try HTTPServerTLSIdentity(pemCertificateChain:Data(repeating:cert,count:17),pemPrivateKey:key) }
        #expect(throws:HTTPServerTLSIdentity.Failure.mismatchedKey) { try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:other) }
    }
}

private extension Data {
    init(repeating element:Data,count:Int) {
        self.init()
        for _ in 0..<count { append(element) }
    }
}
