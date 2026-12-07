# Hummingbird candidate and TLS contract for approval

**Status (2026-12-06):** the maintainer ratified Hummingbird 2.29.0 as the backend qualification candidate and explicitly approved this TLS contract and its source break in the Codex chat. This decision does not admit the official dependency graph, security review, platform runtime, merge, or release. The [Control Tower review](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/20#pullrequestreview-6212547359) was the preceding recommendation. SDK baseline `b6605527f05e129761129a2df96d83e2af60912b`, tree `e97d5d95b858f6d1a7d93303c4eb00feaa98b673`.

## Candidate verification

Official Hummingbird [2.29.0](https://github.com/hummingbird-project/hummingbird/releases/tag/2.29.0) is the latest stable GitHub release and 2.x tag on 2026-12-06. Tag commit `aa61ccf3fe6e6c012823a0c08a45d79855a26ee0`, tree `241a52e016e41695ca8b6452dfc66363d44d36a9`, manifest blob `b93f17cdbeeaac73f9d11ac71fe7a8c2c9e989b4`. The manifest's macOS 11/iOS 15 package floor and macOS 14/iOS 17 Hummingbird availability macro are statically consistent with SDK macOS 15/iOS 18; they do not prove build or runtime compatibility. The root lock has 28 pins; the existing versions for all 15 unconditional candidate direct package dependencies meet that manifest's direct minimum and major ranges. This is not a resolved graph: traits, transitive constraints, products, upstream fixes, and actual pin changes remain to be checked after authorization. Preserve unrelated pins where feasible.

The upstream [GHSA-rgp4-jj2h-f9h9](https://github.com/hummingbird-project/hummingbird/security/advisories/GHSA-rgp4-jj2h-f9h9) affects versions through 2.28.1 and lists 2.29.0 as fixed. Three earlier public upstream advisories list 2.26.0 as fixed. GitHub's Swift advisory queries for both `hummingbird@2.29.0` and `Hummingbird@2.29.0` returned no matching records on 2026-12-06. These queries are not a complete security audit or a scan of the resolved transitive graph.

## Proposed SDK-owned public identity

```swift
public struct HTTPServerTLSIdentity: Sendable {
    public enum Failure: Error, Sendable, Equatable {
        case invalidSize, invalidCertificateChain, invalidPrivateKey, mismatchedKey
    }
    public init(pemCertificateChain: Data, pemPrivateKey: Data) throws
}

// Change the second associated value of the existing case:
case protectedResource(any HTTPAccessPolicy, HTTPServerTLSIdentity)
```

Proposed initial contract: PEM certificate chain and private-key bytes; nonempty, at most 1 MiB for the chain and 64 KiB for the key, at most 16 certificates; reject malformed input and a leaf/key mismatch before listener startup. Reject rather than falling back to plaintext. Keep private-key material out of diagnostics; Swift `Data` may be copied, so no zeroization guarantee is implied. Parsing, key matching and error mapping are implemented and covered by the candidate TLS identity test; wider security and platform qualification remain open. A client loads the bytes itself, constructs the identity with `try`, and supplies it to the existing protected-resource case. Loopback development and its restrictions remain unchanged.

**Source-breaking and narrower:** the existing public associated value is `NIOHTTPServerConfiguration.TransportSecurity.TLSCredentials`; its opaque backing has no public extraction API. Existing examples and tests using `.x509(.pemBytes(...))` must migrate. This PEM-only proposal does not preserve the old credential factory surface for DER and files, typed X.509 values, reloading, or other credential modes. The maintainer explicitly accepted this narrower contract for the development candidate. This proposal does not establish mutual TLS support. No shim that retains the obsolete server dependency is proposed.

## Implementation and outstanding qualification

Use `HummingbirdCore` and `HummingbirdTLS`; add the whole framework only for a demonstrated missing capability. Replace the listener, body reader, response writer and lifecycle integration while retaining the domain, authorization, ingress/admission, authority/origin, request-owner, mailbox, SSE, cancellation and deadline logic. Read local authority from the actual socket channel, not forwarded headers. Enforce a strict SDK-owned connection limit: the candidate's available-connections read gate alone is not proof of a hard cap. Respect request-body consumption rules for inbound-close handling, and test disconnect/half-close, blocked writer and concurrent saturation rather than assuming them.

Remove `swift-http-server` and `HTTPAPIs` server dependencies and their obsolete imports in the same migration. The root retains the existing exact `swift-collections` pin in the provisional graph; Hummingbird Core also uses its `DequeModule`. Exercise resolution and exact graph accounting, Debug compilation, optimized linking, real loopback HTTP and TLS exchanges, inherited conformance and ownership tests, credential negative cases, and minimum-platform qualification. Do not retain both production server implementations. Approval of this proposal is not approval of merge, release, or any separate official dependency/platform gate.
