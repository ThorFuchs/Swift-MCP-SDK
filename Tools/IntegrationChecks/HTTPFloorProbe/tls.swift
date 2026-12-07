import NIOSSL
func check(_ certificate: [NIOSSLCertificate], _ key: NIOSSLPrivateKey) throws {
    let configuration = TLSConfiguration.makeServerConfiguration(certificateChain: certificate.map { .certificate($0) }, privateKey: .privateKey(key))
    let context = try NIOSSLContext(configuration: configuration)
    _ = NIOSSLServerHandler(context: context)
}
