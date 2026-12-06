import NIOHTTPServer
func check(_ listener: NIOHTTPServer.Type, _ configuration: NIOHTTPServerConfiguration.Type,
           _ credentials: NIOHTTPServerConfiguration.TransportSecurity.TLSCredentials.Type) {
    _ = listener; _ = configuration; _ = credentials
}
