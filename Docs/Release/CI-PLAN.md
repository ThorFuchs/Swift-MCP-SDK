# CI and qualification contract

No workflow has been enabled by U01. No hosted spending or automatic builds
on private/untrusted PRs. A new repository requires separately verified runner
registration and least-privilege checkout; never reuse donor credentials
implicitly. No production secrets in fixture logs.

| Lane | Scope | Required proof |
| --- | --- | --- |
| Native macOS 15 ARM64 | A, B, C | Debug/Release, real floor runtime |
| Native macOS 27 ARM64 | A, B, C | Debug/Release, early EOF and native write suspension |
| iOS/iPadOS 18 | B, C, D | Product-specific build/link and actual floor device runtime |
| iOS/iPadOS 27 | B, C, D | Real-device foreground/background transition, recovery |
| Ubuntu ARM64 | A, B, C | Native Debug/Release runtime |
| Ubuntu x86_64 | A, B, C | Native Debug/Release runtime |

Apple mobile device coverage is not replaced by simulator build. Profile D
tests listener ownership, LAN consent, authentication, background shutdown
and recovery; never promises a permanent mobile daemon. Profile C separately
tests direct in-process dispatch and real HTTP loopback. STDIO and subprocess
not linked into applicable iOS consumers.

Gate progression: scaffold metadata -> dependency probe -> exact transplant ->
platform smoke -> all applicable SDK tests + matching fixtures + frozen
requirements-based server/client referee -> external versioned consumers ->
API symbol graphs/DocC/license/SBOM -> maintainer admission. Distinguish
SKIPPED and WARNING from SUCCESS. No cross-architecture/runtime claims from
compile-only evidence. Use the same exact tree and graph for each final lane.
Only one heavy native Studio qualification at a time by default. Preserve
original failure archives and re-run only missing evidence when scope permits.

Exact Ubuntu LTS, Swift image digest, runner labels, device provisioning and
workflow pins remain open U02/U06 decisions.
