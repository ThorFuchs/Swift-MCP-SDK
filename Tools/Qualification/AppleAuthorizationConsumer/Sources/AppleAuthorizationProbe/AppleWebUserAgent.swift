// SPDX-License-Identifier: Apache-2.0
import AuthenticationServices
import Foundation
import MCPClientAuthorization

/// Host feasibility adapter, not an SDK product. The host provides an
/// actual presentation window; only the SDK owns OAuth state, PKCE and tokens.
@MainActor public final class AppleWebUserAgent: NSObject, AuthorizationUserAgent,
    ASWebAuthenticationPresentationContextProviding {
    private enum Failure: Error { case invalidConfiguration, busy, rejected, platformFailure, startFailed, timedOut }
    private let anchor: ASPresentationAnchor
    private let timeout: Duration
    private let ephemeral: Bool
    private var active = false

    public init(anchor: ASPresentationAnchor, timeout: Duration = .seconds(300),
                prefersEphemeral: Bool = true) throws {
        guard timeout >= .seconds(1), timeout <= .seconds(600) else { throw Failure.invalidConfiguration }
        self.anchor = anchor; self.timeout = timeout; ephemeral = prefersEphemeral
        super.init()
    }

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { anchor }

    public func authorize(_ request: AuthorizationRequest) async throws -> URL {
        try Task.checkCancellation()
        guard !active else { throw Failure.busy }
        guard let target = CallbackTarget(request.redirectURI),
              let initial = URLComponents(url: request.url, resolvingAgainstBaseURL: false),
              initial.scheme == "https", initial.host?.isEmpty == false,
              initial.user == nil, initial.password == nil, initial.fragment == nil else {
            throw Failure.invalidConfiguration
        }
        active = true
        defer { active = false }
        let gate = BrowserGate()
        let session = ASWebAuthenticationSession(url: request.url, callback: .customScheme(target.scheme)) { url, error in
            if let error {
                if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    gate.resolve(.cancelled)
                } else { gate.resolve(.platformFailure) }
            } else if let url, target.accepts(url) {
                gate.resolve(.callback(url))
            } else { gate.resolve(.rejected) }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = ephemeral
        var needsCancel = false
        defer {
            gate.resolve(.cancelled)
            if needsCancel { session.cancel() }
        }
        try Task.checkCancellation()
        guard session.start() else { gate.resolve(.startFailed); throw Failure.startFailed }
        needsCancel = true
        let result = await gate.wait(timeout: timeout)
        switch result {
        case .callback, .rejected, .platformFailure:
            needsCancel = false // platform has already completed
        default: break
        }
        try Task.checkCancellation()
        switch result {
        case .callback(let url): return url
        case .cancelled: throw CancellationError()
        case .timedOut: throw Failure.timedOut
        case .rejected: throw Failure.rejected
        case .platformFailure: throw Failure.platformFailure
        case .startFailed: throw Failure.startFailed
        }
    }
}
