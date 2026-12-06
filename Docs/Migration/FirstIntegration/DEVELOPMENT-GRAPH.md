# First integrated SDK development graph

This branch is a reversible development integration, not RC1, donor cutover or platform/dependency admission. The SDK main base is `d426c140d10a8c5997bd0893f94bf44a25a46afc`. The exact Core and HTTP sources are recorded in `source-conservation.json`. The conservation commit precedes SDK-local adaptations.

The root manifest combines the 15 Core and four HTTP donor products, their 21 source targets (including two non-public targets), and 20 inherited root test targets. HTTP-to-Core edges name in-package Core targets; the mutable donor `main` package is removed. `MCPInProcess` is not implemented or advertised as a product here.

Core constraints come from its donor manifest. HTTP adds its donor constraints for SwiftNIO, AsyncHTTPClient, swift-http-api-proposal and swift-collections. The HTTP donor's exact `swift-http-server` revision `0b8f1691b83a6cedbe1c15096e6b8d7f485d59a9` is a provisional development witness only. The HTTP 1.6.0 collections constraint and Core's 1.2.0 Swift-SQLite minimum are retained. The donor lockfiles are conserved under `Docs/DonorProvenance`; they conflict on several transitive versions and are not an integrated resolution receipt. The integrated lockfile is generated only by an actual resolver; any graph drift must be reported and reviewed.

The root platform declarations retain the approved SDK planning floors macOS 15 and iOS 18. The HTTP donor manifest declared macOS 27; this development merge does not establish HTTP build or runtime support at either SDK floor. Mobile dependency isolation, actual minimum-OS tests, official version-based upstream graph, H3 optimized backend linking, external consumers, donor final qualification, preservation and release gates remain open.

The original shared example catalogs differ. Core's remains `Examples/Shared/ExampleCatalog.swift`, while HTTP's is conserved at `Examples/HTTPShared/ExampleCatalog.swift`; the HTTP example symlink is changed in this adaptation to point to its own catalog. Donor scripts and historical documentation are preserved for provenance; historical workflows are not installed as SDK CI or executed automatically.
