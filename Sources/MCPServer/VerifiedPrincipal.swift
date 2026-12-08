// SPDX-License-Identifier: Apache-2.0
import MCPProtocol

/// Identity and scopes supplied by the host after its verification step.
///
/// This value is separate from self-reported client metadata. Constructing it
/// stores the supplied values; it does not authenticate a peer, verify a token
/// or decide access. The host is responsible for establishing their trust.
/// Equality includes the subject, issuer, resource and scopes. The `ScalarText`
/// components use exact UTF-8 identity rather than Unicode normalization.
public struct VerifiedPrincipal: Sendable, Equatable {
    /// The subject identity supplied by the host.
    public let subject: ScalarText
    /// The issuer identity supplied by the host.
    public let issuer: ScalarText
    /// The protected resource identity supplied by the host.
    public let resource: ScalarText
    /// The scope values supplied by the host; their order is not significant.
    public let scopes: Set<ScalarText>
    /// Stores the host-supplied identity and scopes without verifying them.
    ///
    /// - Parameters:
    ///   - subject: The verified subject identity.
    ///   - issuer: The verified issuer identity.
    ///   - resource: The verified protected resource identity.
    ///   - scopes: The scopes established by the host.
    public init(subject: ScalarText, issuer: ScalarText, resource: ScalarText, scopes: Set<ScalarText>) {
        self.subject = subject
        self.issuer = issuer
        self.resource = resource
        self.scopes = scopes
    }
}
