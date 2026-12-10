# RC1 implementation power wave — 2026-12-10

Status: **SOURCE CANDIDATE / NATIVE NOT RUN / RC1 HOLD**.

Base: `4bf509fe241c9c52fee87b024515d02dfbe790bc` (R6-B qualification tooling #53).
Keep the independently reviewed source/receipt history immutable; changes below require new source-bound qualification.

## Implemented source and intended policies

| IC | Source commit | Scope |
|---|---|---|
| IC03 | `14e6947514bf7f0a277eb90ff5179bebaa0b0a78`, `d9414c5058e9df11e42e23479ac8391841484ece` | Structured write deadline for consuming response head and static response, physical channel close on expiry/cancellation, mailbox expiry election, correlated observation for head/body/static. Existing H4 body-overlap witness remains required. New invocation witness is not proof of actual suspension. |
| IC02 | `2a281d9146419a5ec39ceff2da1dbbc6a686d4df` | Atomic exact-key retention ledger; wait cap 4096 entries/1 MiB logical identity bytes; follow cap 4096 requested rows/1 MiB logical identity bytes, 64 MiB retained terminal encoding envelope; client lifetime checks; no silent eviction/retry or partial completion. Per-operation limits, not process RSS bounds. Explicit policy review required. |
| IC05 | `d6d02dc081f2e84f968f5ff584fd0aa5ccb311e0`, `d9414c5058e9df11e42e23479ac8391841484ece` | Exactly one valid supported HTTP response media type, exact type/subtype matching, validated parameters; reject ambiguous/lookalike response metadata before delivering the payload. |
| IC06 | `92ba3ce11fb780231259ff52c1dbff6493e10b2d` | Independent minimal consumer package with two SDK products and a portable library; candidate/official-version preparation and actual resolved checkout audit. No device or full target-closure claim. |
| IC04 | `a7bd481061f0ad836a5a05d9ddb2170e204dd64c` | Prepared, not applied: WireCodec opt-in plain constructed integers, seven manifests and new protocol tests. All eight existing patch preimages and hunk contexts checked. Official 1.11.0 and complete graph review required before activation. |
| IC07 | Separate SEC04/security lane | Unchanged; security graph, review and shipping admission remain independent. |

No active package manifest, lockfile, generated protocol resource or golden conformance fixture changed by the implementation wave. No version release or merge. Swift-JSON proposal #106 specifies preserved-mode opt-in ordinary decimal spelling for constructed integral values up to 21 digits. Existing parsed spellings remain unchanged; this is not a universal ban on exponent notation.

## Local isolated controls — actual execution

Environment: Linux x86_64, Swift 6.2.1, Swift language mode 6. Exact standalone production helper files compiled with their small harnesses, both without optimization and with `-O`, and all six executables exited successfully. These are isolated controls, not root tests, NIO/Hummingbird integration, mobile, real provider or release qualification.

| Helper | Unoptimized | Optimized |
|---|---:|---:|
| HTTPWriteDeadline | 128 | 128 |
| TaskRetentionLedger | 480 | 480 |
| HTTPResponseMediaType | 22 | 22 |
| Total | 630 | 630 |

Source Git blob identities and SHA-256 of exact bytes:
- HTTPWriteDeadline.swift: `880092525f0f3f6ca8d207081579ca70cc06a5bf`; `02f90b1ae65b5604e642cd63edfed323fdef32de6fa0701203b6d7bd65a4a3ca`
- TaskRetentionLedger.swift: `d1bdbd6517033f81fd8fedffe0cecea6444be0fb`; `207698f5eda4472d07d33ef089d5b83324cbbaf6fa9228809eba870e9e815cce`
- HTTPResponseMediaType.swift: `5e8e5744eb63610f11a59556eca7580b47450eab`; `8276552066b9ac640f79baa5a2a7631fd1d899dcf4b91ea5fc7941ffe173ab9c`

Harnesses and reproduction commands are in Tools/Qualification/PowerWave. The full SDK source and package tests have not been built/run for this new candidate. The independent consumer's preparation, resolution, and runtime are not executed. No automatic CI or remote heavy run is requested.

## Historical Run 005 operator return — not transferred to this source

SDK `7e087b918e045e8dbe87795c704ca7ae89b0b914`, tree `e4d6b39a625ab39636cfa7b5d317327c96fdff67`, lock SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`.
Ubuntu 24.04 x86_64 Swift 6.4.2 Debug. Operator-reported gate exit 0/completed/JOINED, 29 functions, 34 minimum cases, four groups 15/2/5/7, clean classification, 1779.349988434 s.
- summary and checkpoint: `31a2ccf55d39ab8a03d2decf9ba89d2ce6e326e2658f877554b5f9307bc149b9`
- preflight: `2706dd9e5f625e17e08e2c56496b134220a51957064285a3806c7463ad44ba47`
- gate receipt: `cf0da7e8074cd205fa249373d2aff7a87ac71d9888608a6db4f8129bae36c836`
- classification: `0b0af41284b119db626410a49fade5da99d7d74a945e21939a054f10a68f64a1`
- stdout: `a964b15e2b394d3adf94b6f183c0f86c13f39f435b8470f745e8743d0832c217`
- stderr: `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`
- before/after graph stdout: `c3bfdaacf5e3e6f5f40cd5246746793bcd5e4d4b630a060325a3da27c79d6bf7` / `9389fb6b7f03a9c95dd85a33c3a74f2c8e56e6a1303cc7635fe2fc13c6c37c27`
- driver: `9adb13a9024fbd2f9c5da16f79f7b98b29a8c9edf77bb1b43b9f24faaf6eca58`

The operator return is internally consistent, but raw archives have not been independently rehashed here. R6-A sampling authority native confirmation remains outstanding. Do not copy fixture hashes or launch old source-bound P05 drivers against the new head.

## Next admission

1. Review the new limits and exact owner/timeout contracts; native focused tests (Tasks, MCPHTTP and MCPHTTPClient), including actual H4 overlap and head/static stalled-write cases. Current tests cannot prove the physical stall. Complete missing witnesses without weakening their criteria.
2. Activate IC04 only against the verified official Swift-JSON release, resolve the exact candidate graph and rebuild root and fixtures. Keep existing integer-wire regressions; add activation tests. Preserve historical evidence.
3. IC06 resolve/audit standalone consumer and link closure, complete Apple Foundation Models / authorization feasibility and required native/device proofs. IC07 retain separate security gate, approved graph, final provenance and SBOM review.
4. Only then consolidate the RC1 candidate and qualify exact final Debug/Release, conformance, external consumers, platform matrix and final API/docs. Full Tasks product expansion and advanced authorization remain follow-on waves, not newly added release scope.

No measured denominator exists for a 99.9% implementation-completion claim.
