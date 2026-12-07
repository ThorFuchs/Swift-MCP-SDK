// SPDX-License-Identifier: Apache-2.0
import Foundation
import NIOSSL

/// Validated PEM certificate chain and private key for an HTTP server.
public struct HTTPServerTLSIdentity: Sendable {
    public enum Failure: Error, Sendable, Equatable {
        case invalidSize, invalidCertificateChain, invalidPrivateKey, mismatchedKey
    }
    let configuration: TLSConfiguration

    public init(pemCertificateChain: Data, pemPrivateKey: Data) throws {
        guard !pemCertificateChain.isEmpty, pemCertificateChain.count <= 1_048_576,
              !pemPrivateKey.isEmpty, pemPrivateKey.count <= 65_536 else { throw Failure.invalidSize }
        let certificates: [NIOSSLCertificate]
        do { certificates = try NIOSSLCertificate.fromPEMBytes(Array(pemCertificateChain)) }
        catch { throw Failure.invalidCertificateChain }
        guard !certificates.isEmpty, certificates.count <= 16 else { throw Failure.invalidCertificateChain }
        let key: NIOSSLPrivateKey
        do { key = try NIOSSLPrivateKey(bytes:Array(pemPrivateKey),format:.pem) }
        catch { throw Failure.invalidPrivateKey }
        let config = TLSConfiguration.makeServerConfiguration(certificateChain:certificates.map { .certificate($0) },privateKey:.privateKey(key))
        do { _ = try NIOSSLContext(configuration:config) }
        catch { throw Failure.mismatchedKey }
        configuration = config
    }
}
