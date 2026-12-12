# RC1 dependency, license and advisory preflight

**Disposition: REVIEW_REQUIRED — not dependency, license or security admission.** This is a read-only snapshot of the root SwiftPM graph from clean instrumented candidate `07317eece78f15de8556014744905e3261329338`, tree `6abe99e6241cba8b55b7adb9b46e36e4e85fc022`. It does not cover every embedded native component or the separately resolved conformance tooling. Do not upgrade or change a pin based on this preflight without review.

## Exact graph and SBOM

The recorded Debug run's root graph has SHA-256 `573b6bb58d1e87eef505fb7dac476764c4d755687666d3a87e1d91c6664afda5`; the unchanged root lock has SHA-256 `2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16`. The graph contains 17 direct packages, 27 distinct locked packages and 75 deduplicated dependency edges. All 27 source checkouts matched their locked revisions and had clean tracked status during generation.

The [CycloneDX 1.6 SBOM](RC1-DEPENDENCY-SBOM.cdx.json) records those exact package identities, versions, revisions, source URLs and graph edges. It intentionally does not claim concluded component licenses or identify unenumerated embedded native components. Its SHA-256 is `6847153dae32145c0fe02612ba8b66c8727aab56ddc734d53ead657ad5e7271b`. It validated against the [official CycloneDX schema](https://github.com/CycloneDX/specification/blob/268705713f7096049b94bff0ad7a069ed693c350/schema/bom-1.6.schema.json) at commit `268705713f7096049b94bff0ad7a069ed693c350`; schema SHA-256 `18f57f7482593bad9f21b4feed09084640cbeff419d62ad5090c5ceccca5b37d`.

The [machine-readable evidence](RC1-DEPENDENCY-EVIDENCE.json) records every tracked license/notice filename, exact SHA-256 and immutable source URL. The [generator](../../Scripts/build-rc1-dependency-evidence.py) validates checkout revisions, graph/lock identities and the local CycloneDX schema before writing the two outputs. The recorded run used Python 3.9.6, `jsonschema` 4.25.1 and `referencing` 0.36.2; generator SHA-256 `4571843a4f0c1e8d7caa795c26391be91c8f3ac0249aa7da665a7d5632cc4a89`. These are host tooling identities, not new SDK dependencies.

A subsequent [per-component obligation and native-source review](RC1-NATIVE-COMPONENT-REVIEW.md) identifies additional terms and a BoringSSL security finding; the [proposed NOTICE](RC1-PROPOSED-NOTICE.md) remains a draft pending distribution-scope and legal review.

## Licenses and notices

All 27 checkout-root license files contain the Apache License 2.0 heading. Across the 27 tracked trees, 58 filenames matching LICENSE, LICENCE, COPYING or NOTICE were inventoried. The exact texts and hashes were preserved in the private evidence archive below. Root headings are evidence of declared text, not a conclusion about all bundled code or distribution compatibility.

Apache 2.0 distribution obligations include providing the license, retaining applicable notices and identifying modified files. The actual dependency NOTICE files and nested third-party terms require review before a final SDK NOTICE and redistribution decision. In particular, `swift-nio-ssl/NOTICE.txt` identifies bundled BoringSSL and refers to combined ISC/OpenSSL terms; `swift-crypto/NOTICE.txt` also requires review. This scan does not establish that filename matches capture every embedded license, generated artifact, platform-specific binary or third-party attribution.

## Reviewed Swift advisories

On 2026-12-07 at approximately 10:43:59 UTC, the [GitHub reviewed Swift advisory feed](https://api.github.com/advisories?ecosystem=swift&type=reviewed&per_page=100) returned 67 advisories; the raw response SHA-256 is `324cbf6dde39f9c437cc8d89d2e46799ae239fe0f02c079d25804e6c9ce5bcd7`. Exact normalized repository URLs matched 30 affected-version ranges across seven locked packages. The locked stable versions fell in **zero** of those 30 ranges; none of those matched ranges was unparseable by the bounded numeric comparator. Individual ranges, GHSA links, versions and results are in the machine-readable evidence.

This is not a vulnerability clearance. GitHub supports reviewed Swift advisories ([GitHub announcement](https://github.blog/changelog/2023-06-19-dependency-graph-dependabot-alerts-and-advisory-database-now-support-swift-advisories/)), but this query does not cover unreviewed advisories, unpublished vulnerabilities, different package-name aliases, embedded C/C++ and BoringSSL components, other ecosystems, or future disclosures. Security review, provenance verification, license compatibility, full NOTICE/SBOM coverage and release admission remain open.

## Private evidence and reproduction

The actual 58 tracked license/notice files, reviewed advisory response, exact schema files, generator and generated outputs are preserved in `rc1-dependency-evidence-07317ee-r3.tar.gz`, 160,451 bytes, SHA-256 `22487d1956ccb57c47e364fc7a8e07e88dfe3121f08b619609de2e57ab4e5246`; every archived member was rehashed. The earlier archives remain separate: `rc1-dependency-evidence-07317ee.tar.gz`, 160,231 bytes, SHA-256 `3fb66d56c323d956cb09736466af093b4c8a1d601c6bffd8ed60188e24052166`, and `rc1-dependency-evidence-07317ee-r2.tar.gz`, 160,265 bytes, SHA-256 `60f29cc5f5816da8245112171cab58b577ef4fbdd6e1ee1e1496b179a470624b`. All three generators produced byte-identical SBOM and evidence outputs. The final generator's synthetic wrong-source and optimized-Python controls were rejected, and a synthetic affected version was detected. The advisory timestamp is the retrieved file's local modification time, not an asserted server timestamp.

With those recorded inputs available, the generator's exact invocation was:

```sh
python3 -B Scripts/build-rc1-dependency-evidence.py \
  --run-dir .build/conformance/2026-12-07T10-06-48-665Z-all-debug \
  --advisories /private/tmp/rc1-acceleration-swift-advisories.json \
  --schema-dir /private/tmp/rc1-cyclonedx-schema \
  --output-dir /private/tmp/rc1-acceleration-dependency-evidence-r3
```

The later [SEC01 review](RC1-SECURITY-CLOSURE.md) and [repository-scoped enriched evidence](RC1-DEPENDENCY-EVIDENCE-ENRICHED.json) identify three additional in-range Swift Crypto advisories. This does not replace or alter the historical feed result above. Security admission remains HOLD.
