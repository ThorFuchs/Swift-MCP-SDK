// SPDX-License-Identifier: Apache-2.0
import Foundation
import AsyncHTTPClient
import Synchronization
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#endif
import JSON
import MCPProtocol
import MCPServer
import MCPClient
import MCPHTTP
import MCPHTTPAuthorization
import MCPHTTPClient
import MCPClientAuthorization

private enum WitnessFailure: Error { case unexpected(String) }
private func require(_ value: Bool,_ message: String) throws { guard value else { throw WitnessFailure.unexpected(message) } }
private func json(_ text: String) throws -> JSON { try JSONParser().parseWithReport(Array(text.utf8)).result }
private func variable(_ key:String) throws -> String {
    guard let value=ProcessInfo.processInfo.environment[key],!value.isEmpty else { throw WitnessFailure.unexpected("missing "+key) }
    return value
}
private struct SyntheticVerifier: TokenVerifier {
    let issuer:String, resource:String
    func verify(_ bearerToken:String,forResource requested:ScalarText) async throws -> VerifiedAccessToken {
        guard requested.description == resource else { throw WitnessFailure.unexpected("wrong resource") }
        let prefix = issuer == ProcessInfo.processInfo.environment["RC1_ISSUER_ONE"] ? "one" : "two"
        let scopes:Set<ScalarText>
        var tokenIssuer=issuer,tokenResource=resource
        switch bearerToken {
        case "synthetic-\(prefix)-read": scopes=[ScalarText("read")]
        case "synthetic-\(prefix)-write", "synthetic-\(prefix)-refresh": scopes=[ScalarText("read"),ScalarText("write")]
        case "synthetic-foreign-issuer": scopes=[ScalarText("read")];tokenIssuer="https://wrong-issuer.invalid"
        case "synthetic-foreign-resource": scopes=[ScalarText("read")];tokenResource="https://wrong-resource.invalid"
        default: throw WitnessFailure.unexpected("invalid synthetic credential")
        }
        let principal=VerifiedPrincipal(subject:ScalarText("synthetic-principal"),issuer:ScalarText(tokenIssuer),resource:ScalarText(tokenResource),scopes:scopes)
        return VerifiedAccessToken(principal:principal,expiresAtUnixSeconds:4_000_000_000)
    }
}
private final class Agent: AuthorizationUserAgent, Sendable {
    let issuers:[String], resource:String
    private let requests=Mutex<[String]>([])
    init(issuers:[String],resource:String) { self.issuers=issuers;self.resource=resource }
    var count:Int { requests.withLock { $0.count } }
    func authorize(_ request:AuthorizationRequest) async throws -> URL {
        try require(issuers.contains(request.issuer),"unexpected issuer")
        guard let components=URLComponents(url:request.url,resolvingAgainstBaseURL:false) else { throw WitnessFailure.unexpected("authorization URL") }
        let values=Dictionary((components.queryItems ?? []).compactMap { item in item.value.map { (item.name,$0) } },uniquingKeysWith:{ first,_ in first })
        try require(values["response_type"] == "code" && values["code_challenge_method"] == "S256" && values["resource"] == resource,"authorization request")
        guard let state=values["state"],let challenge=values["code_challenge"],let scope=values["scope"] else { throw WitnessFailure.unexpected("PKCE/state/scope") }
        let index = request.issuer == issuers[0] ? "one" : "two"
        let code=index+"|"+challenge+"|"+scope
        var callback=URLComponents(url:request.redirectURI,resolvingAgainstBaseURL:false)!
        callback.queryItems=[.init(name:"code",value:code),.init(name:"state",value:state),.init(name:"iss",value:request.issuer)]
        guard let url=callback.url else { throw WitnessFailure.unexpected("callback") }
        requests.withLock { $0.append(index) }
        return url
    }
}
private final class CancellationProbe: Sendable {
    private let state = Mutex((entered: false, cancelled: false))
    private let writes = Mutex(0)
    private let echoes = Mutex(0)
    func recordEcho() { echoes.withLock { $0 += 1 } }
    var echoCount: Int { echoes.withLock { $0 } }
    func recordWrite() { writes.withLock { $0 += 1 } }
    var writeCount: Int { writes.withLock { $0 } }
    func markEntered() { state.withLock { $0.entered = true } }
    func markCancelled() { state.withLock { $0.cancelled = true } }
    var entered: Bool { state.withLock { $0.entered } }
    var cancelled: Bool { state.withLock { $0.cancelled } }
}
private func waitUntil(_ condition: @escaping @Sendable () async -> Bool) async throws {
    let deadline = ContinuousClock.now.advanced(by: .seconds(10))
    while !(await condition()) {
        guard ContinuousClock.now < deadline else { throw WitnessFailure.unexpected("bounded cancellation wait") }
        try await Task.sleep(for: .milliseconds(5))
    }
}
private func makeServer(probe: CancellationProbe) async throws -> Server {
    let echo = ToolRegistration(definition: try json(#"{"name":"echo","inputSchema":{"type":"object","properties":{"region":{"type":"string","x-mcp-header":"Region"}},"required":["region"]}}"#)) { input, context in
        guard case .value(let args) = input,
              args.objectValue?["region"]?.stringValue == "Zürich",
              context.principal.subject == ScalarText("synthetic-principal"),
              context.principal.scopes.contains(ScalarText("read")) else {
            throw WitnessFailure.unexpected("echo input or principal")
        }
        probe.recordEcho()
        _ = try await context.progress(JSONNumber(integer: 1), total: JSONNumber(integer: 1))
        return try json(#"{"resultType":"complete","content":[{"type":"text","text":"Zürich"}]}"#)
    }
    let greeting = ResourceProvider(definition: try json(#"{"name":"greeting","uri":"demo://greeting"}"#)) { _, _ in
        try json(#"{"resultType":"complete","contents":[{"uri":"demo://greeting","text":"Hello"}]}"#)
    }
    let prompt = PromptProvider(definition: try json(#"{"name":"greet"}"#)) { _, _ in
        try json(#"{"resultType":"complete","messages":[{"role":"user","content":{"type":"text","text":"Hello"}}]}"#)
    }
    let write=ToolRegistration(definition:try json(#"{"name":"write","inputSchema":{"type":"object"}}"#)) { _,_ in
        probe.recordWrite()
        return try json(#"{"resultType":"complete","content":[{"type":"text","text":"accepted"}]}"#)
    }
    let admin=ToolRegistration(definition:try json(#"{"name":"admin","inputSchema":{"type":"object"}}"#)) { _,_ in
        try json(#"{"resultType":"complete","content":[{"type":"text","text":"unexpected"}]}"#)
    }
    let wait = ToolRegistration(definition:try json(#"{"name":"cancel_wait","inputSchema":{"type":"object"}}"#)) { _,_ in
        probe.markEntered()
        do { try await Task.sleep(for: .seconds(60)) }
        catch is CancellationError { probe.markCancelled(); throw CancellationError() }
        return try json(#"{"resultType":"complete","content":[]}"#)
    }
    return try await Server.make(info:json(#"{"name":"https-oauth-consumer","version":"development"}"#),
        catalog:ServerCatalog(tools:[write,admin,wait,echo],resources:[greeting],prompts:[prompt]),
        cursors:CursorProtector(keys:[.init(identifier:ScalarText("consumer"),material:Data(repeating:1,count:32))],active:ScalarText("consumer"),clock:{1000}))
}
private func withServer(core:Server,port:Int,issuer:String,resource:String,cert:Data,key:Data,
                        mode: HTTPTransport.ResponseMode = .json, operation:@escaping @Sendable () async throws -> Void) async throws {
    let verifier=SyntheticVerifier(issuer:issuer,resource:resource)
    let scopes=ScopePolicy(baseline:[ScalarText("read")],targets:[.init(method:.callTool,name:ScalarText("write")): [ScalarText("write")],.init(method:.callTool,name:ScalarText("admin")): [ScalarText("admin")]])
    let middleware=try AuthorizationMiddleware(verifier:verifier,resource:ScalarText(resource),issuers:[ScalarText(issuer)],policy:scopes,now:{1000})
    let metadata=try await ProtectedResourceMetadata(resource:ScalarText(resource),authorizationServers:[issuer],scopes:["read"])
    let policy=try HTTPAuthorizationPolicy(middleware:middleware,metadata:metadata)
    let identity=try HTTPServerTLSIdentity(pemCertificateChain:cert,pemPrivateKey:key)
    let listener=try HTTPTransport(server:core,configuration:.init(host:"127.0.0.1",port:port,
        authority:AuthorityPolicy(authorities:["localhost"],origins:[],portPolicy:.boundListener),
        security:.protectedResource(policy,identity),responseMode:mode,drainMilliseconds:1000))
    let ready=AsyncStream<HTTPTransport.Address>.makeStream(bufferingPolicy:.bufferingNewest(1))
    let run=Task { defer { ready.continuation.finish() }; try await listener.run { ready.continuation.yield($0) } }
    do {
        var iterator=ready.stream.makeAsyncIterator()
        guard let bound=await iterator.next() else { throw WitnessFailure.unexpected("listener readiness") }
        try require(bound.port == port && bound.tls,"bound TLS listener")
        try await operation()
        await listener.shutdown();try await run.value
        let activity=await listener.activity, coreActivity=await core.activity
        try require(activity.connections==0 && activity.requests==0 && coreActivity.active==0 && coreActivity.requests==0,"listener join")
    } catch {
        let original=error
        await listener.shutdown();run.cancel()
        do { try await run.value } catch is CancellationError {} catch { FileHandle.standardError.write(Data("HTTPS_CLEANUP_FAILURE\n".utf8)) }
        throw original
    }
}
// Reconciles the old H5 Exchange.swift assertions with current CS3 views.
// TLS metadata is inspected through the already host-owned client, not a
// new SDK networking stack.
private func h5Metadata(_ http: HTTPClient, resource: String, issuer: String) async throws {
    let url = resource.replacingOccurrences(of: "/mcp", with: "/.well-known/oauth-protected-resource/mcp")
    let response = try await http.execute(HTTPClientRequest(url: url), timeout: .seconds(5))
    try require(response.status.code == 200, "metadata status")
    let body = try await response.body.collect(upTo: 65_536)
    let document = try WireCodec.parse(Array(body.readableBytesView), limits: .balanced).result
    try require(document.objectValue?["resource"]?.stringValue == resource, "metadata resource")
    try require(document.objectValue?["authorization_servers"]?.arrayValue?.first?.stringValue == issuer, "metadata issuer")
}
private func h5Exchange(_ client: Client, probe: CancellationProbe, expectedProgress: Int, expectedEchoes: Int) async throws {
    let page = try await client.listTools()
    try require(page.nextCursor == nil && Set(page.items.map(\.name)) == Set(["admin","cancel_wait","echo","write"]), "H5 tools list")
    let progress = Mutex(0)
    let result = try await client.callTool("echo", arguments: json(#"{"region":"Zürich"}"#),
        onProgress: { _ in progress.withLock { $0 += 1 } })
    try require(result.resultType == "complete" && !result.isError && result.text == "Zürich"
                && probe.echoCount == expectedEchoes, "H5 mirrored tool and verified principal")
    try require(progress.withLock { $0 } == expectedProgress, "H5 mode-specific progress")
    try require(try await client.listResources().items.map(\.uri) == ["demo://greeting"], "H5 resources list")
    let contents = try await client.readResource("demo://greeting")
    try require(contents == [.text(uri: "demo://greeting", mimeType: nil, text: "Hello")], "H5 typed resource read")
    try require(try await client.listPrompts().items.map(\.name) == ["greet"], "H5 prompts list")
    let prompt = try await client.getPrompt("greet")
    try require(prompt.messages.count == 1 && prompt.messages[0].role == .user
                && prompt.messages[0].content.text == "Hello"
                && prompt.raw.objectValue?["messages"]?.arrayValue?.count == 1, "H5 typed prompt and raw envelope")
}
private func runWitness() async throws {
    let certPath=try variable("RC1_TLS_CERT"),keyPath=try variable("RC1_TLS_KEY")
    let resource=try variable("RC1_RESOURCE"),first=try variable("RC1_ISSUER_ONE"),second=try variable("RC1_ISSUER_TWO")
    guard let endpoint=URL(string:resource),let port=endpoint.port else { throw WitnessFailure.unexpected("resource URL") }
    let cert=try Data(contentsOf:URL(fileURLWithPath:certPath)),key=try Data(contentsOf:URL(fileURLWithPath:keyPath))
    let probe=CancellationProbe()
    let core=try await makeServer(probe:probe),store=InMemoryTokenStore(),agent=Agent(issuers:[first,second],resource:resource)
    let config=OAuthClientConfiguration(identity:ClientIdentity(preRegistered:[.init(issuer:first,clientID:"synthetic-one",authentication:TokenEndpointAuthentication.none),.init(issuer:second,clientID:"synthetic-two",authentication:TokenEndpointAuthentication.none)]),
        redirectURI:URL(string:"http://127.0.0.1:49152/callback")!,allowsInsecureLoopback:true,requestsOfflineAccess:false,maximumStepUps:1)
    // A host explicitly owns both public AsyncHTTPClient instances and their lifetimes.
    let trusted=HTTPClient(configuration:.init(tlsConfiguration:.forClient(trustRoots:.file(certPath))))
    let untrusted=HTTPClient()
    do {
        try await withServer(core:core,port:port,issuer:first,resource:resource,cert:cert,key:key) {
            do {
                _ = try await Client(transport:HTTPClientTransport(endpoint:endpoint,client:untrusted)).discover()
                throw WitnessFailure.unexpected("invalid trust accepted")
            } catch let failure as WitnessFailure { throw failure }
            catch {
                let classification=(String(reflecting:type(of:error))+" "+String(describing:error)).lowercased()
                try require(classification.contains("tls") || classification.contains("certificate") || classification.contains("trust"),"invalid trust error classification")
            }
            try await h5Metadata(trusted, resource: resource, issuer: first)
            let bare = Client(transport: HTTPClientTransport(endpoint: endpoint, client: trusted))
            do { _ = try await bare.callTool("echo", arguments: json(#"{"region":"Zürich"}"#)); throw WitnessFailure.unexpected("anonymous echo accepted") }
            catch HTTPClientTransportError.status(let status) { try require(status == 401, "anonymous denial") }
            try require(probe.echoCount == 0, "denial no provider effects")
            for bad in ["synthetic-foreign-issuer","synthetic-foreign-resource"] {
                let denied=Client(transport:HTTPClientTransport(endpoint:endpoint,client:trusted,headers:{ [(name:"Authorization",value:"Bearer "+bad)] }))
                do { _ = try await denied.discover();throw WitnessFailure.unexpected("invalid token accepted") }
                catch HTTPClientTransportError.status(let status) { try require(status == 401,"invalid token status") }
            }
            let oauth=OAuthClient(endpoint:endpoint,configuration:config,userAgent:agent,tokenStore:store,client:trusted)
            let client=Client(transport:HTTPClientTransport(endpoint:endpoint,client:trusted,authorization:oauth))
            try require(try await client.discover().supportedVersions.contains("2026-07-28"),"authorized discovery")
            guard let initial=await store.load(endpoint:endpoint) else { throw WitnessFailure.unexpected("initial store") }
            try require(initial.issuer==first && initial.resource==resource && initial.clientID=="synthetic-one" && Set(initial.scopes)==Set(["read"]),"initial identity")
            try await h5Exchange(client, probe: probe, expectedProgress: 0, expectedEchoes: 1)
            // P02: once discovery establishes the authority, step-up may
            // obtain new credentials but may not replay the old application call.
            do {
                _ = try await client.callTool("write")
                throw WitnessFailure.unexpected("established authority replayed write")
            } catch is CancellationError {}
            try require(agent.count==2 && probe.writeCount==0,"step-up obtained credentials without provider execution")
            do {
                _ = try await client.discover()
                throw WitnessFailure.unexpected("retired client was reusable")
            } catch is CancellationError {}
            // This synthetic write has a witnessed zero provider count. The
            // host explicitly elects a new call, not a generic retry policy.
            let steppedUp=Client(transport:HTTPClientTransport(endpoint:endpoint,client:trusted,authorization:oauth))
            try require(try await steppedUp.discover().supportedVersions.contains("2026-07-28"),"fresh authority discovery")
            try require(try await steppedUp.callTool("write").text == "accepted","explicit scope step-up recovery")
            try require(agent.count==2 && probe.writeCount==1,"one step-up and one explicit execution")
            let pending = Task { try await steppedUp.callTool("cancel_wait") }
            do {
                try await waitUntil { probe.entered }
                pending.cancel()
                if case .success = await pending.result { throw WitnessFailure.unexpected("cancelled call succeeded") }
                try await waitUntil { probe.cancelled }
                try await waitUntil { let state = await core.activity; return state.active == 0 && state.requests == 0 }
                try require(try await steppedUp.callTool("write").text == "accepted", "post-cancellation recovery")
                try require(probe.writeCount==2,"one recovery execution")
            } catch {
                pending.cancel(); _ = await pending.result
                throw error
            }
            do { _ = try await steppedUp.callTool("admin");throw WitnessFailure.unexpected("excess scope accepted") }
            catch HTTPClientTransportError.status(let status) { try require(status==403 && agent.count==2,"bounded step-up") }
            guard var saved=await store.load(endpoint:endpoint) else { throw WitnessFailure.unexpected("step-up store") }
            try require(Set(saved.scopes)==Set(["read","write"]) && saved.refreshToken != nil,"stored scopes")
            saved.expiresAt=Date(timeIntervalSinceNow:-60);await store.save(saved,endpoint:endpoint)
            let restored=OAuthClient(endpoint:endpoint,configuration:config,userAgent:agent,tokenStore:store,client:trusted)
            let resumed=Client(transport:HTTPClientTransport(endpoint:endpoint,client:trusted,authorization:restored))
            try require(try await resumed.callTool("write").text == "accepted","refresh")
            try require(probe.writeCount==3,"one restored-grant execution")
            guard let refreshed=await store.load(endpoint:endpoint) else { throw WitnessFailure.unexpected("refresh store") }
            try require(refreshed.accessToken == "synthetic-one-refresh" && refreshed.issuer==first,"refresh persistence")
        }
        try await withServer(core:core,port:port,issuer:second,resource:resource,cert:cert,key:key,mode:.sse) {
            try await h5Metadata(trusted, resource: resource, issuer: second)
            let migrated=OAuthClient(endpoint:endpoint,configuration:config,userAgent:agent,tokenStore:store,client:trusted)
            let client=Client(transport:HTTPClientTransport(endpoint:endpoint,client:trusted,authorization:migrated))
            try require(try await client.discover().supportedVersions.contains("2026-07-28"),"migration discovery")
            guard let saved=await store.load(endpoint:endpoint) else { throw WitnessFailure.unexpected("migration store") }
            try require(saved.issuer==second && saved.resource==resource && saved.clientID=="synthetic-two" && saved.accessToken=="synthetic-two-read", "issuer migration")
            try require(agent.count==3,"migration authorization count")
            try await h5Exchange(client, probe: probe, expectedProgress: 1, expectedEchoes: 2)
            try await migrated.signOut()
            let remaining = await store.load(endpoint: endpoint)
            let signedOut = !(await migrated.isAuthorized)
            let headers = try await migrated.authorizationHeaders(for: endpoint)
            try require(remaining == nil && signedOut && headers.isEmpty, "H5 sign-out")
            do { _ = try await client.discover(); throw WitnessFailure.unexpected("signed-out client reusable") }
            catch is CancellationError {}
            try require(agent.count==3 && probe.echoCount==2 && probe.writeCount==3,"no implicit grant or provider effects")
        }
        try await trusted.shutdown().get();try await untrusted.shutdown().get()
        print("HTTPS_OAUTH tls=verified invalidTrust=rejected discovery=ok pkce=verified bearer=ok isolation=ok")
        print("HTTPS_OAUTH scopeStepUp=bounded refresh=ok store=host-owned issuerMigration=ok shutdown=joined")
        print("HTTPS_CANCELLATION provider=cancelled requestOwners=zero recovery=ok shutdown=joined")
        print("HTTPS_AUTHORITY establishedStepUp=retired automaticReplay=0 freshClient=ok writeExecutions=3")
        print("HTTPS_H5 modes=json,sse metadata=exact mirrors=ok progress=0,1 resources=typed prompts=typed signOut=retired")
        print("HTTPS_OAUTH clientEventLoop=\(String(reflecting:type(of:trusted.eventLoopGroup)))")
    } catch {
        let original=error
        do { try await trusted.shutdown().get() } catch { FileHandle.standardError.write(Data("HTTPS_TRUSTED_CLIENT_CLEANUP_FAILED\n".utf8)) }
        do { try await untrusted.shutdown().get() } catch { FileHandle.standardError.write(Data("HTTPS_UNTRUSTED_CLIENT_CLEANUP_FAILED\n".utf8)) }
        throw original
    }
}
@main struct RC1HTTPSConsumer {
    static func main() async {
        do { try await runWitness() }
        catch { FileHandle.standardError.write(Data("HTTPS_WITNESS_FAILED \(String(reflecting:type(of:error))) \(error)\n".utf8));exit(1) }
    }
}
