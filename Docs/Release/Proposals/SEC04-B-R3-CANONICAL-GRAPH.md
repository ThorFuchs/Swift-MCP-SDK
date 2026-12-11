# SEC04-B-R3 — canonical graph with explicit STDIO seed

**SOURCE_RECOVERY / RUN_004_NOT_RUN / SECURITY_HOLD / RC1_HOLD**

## Native witness and decision

Run 003 parent `c1f9c27d712eb7285d2f2f6684bda33ad99c703e`, tree `7f6f98a8f2aa4a99d422e259383fa24cd181d8f1`, operator summary SHA-256 `d9a5cad34419dfde3046e16811064c6da24b2baead01474630332b4e091d216f`. Four 27-pin root/consumer audits, 108 reported remote checkout verifications; nine completed/joined processes. First three after-lock hashes repeat earlier runs. StdioServer resolver exited zero, HOLD before graph/audit. StdioFixture NOT_RUN. Comparative read-only operator output reports all five before/after hashes checked and root pin-map equality for first four, but NOT StdioServer (after SHA-256 `a74c8b7d9e3325c9c38f725c9f0b233e66a4aa5e7f48114d74571dde416b8862`). 22/27 exact matches; five differing version/revision records, same source locations and kinds:

| Identity | Existing root target version / revision | Unseeded StdioServer version / revision |
|---|---|---|
| async-http-client | 1.35.0 / 4603a8036d921ea999fadb742931546c341f4bd7 | 1.37.1 / d60edb0b2dba4d9f39dce0405e109bd613c3f1e3 |
| swift-certificates | 1.21.1 / 84f03fafeca28c19f5fc4b528df3d22ce8896bd7 | 1.22.0 / 64101f4859486cba9480e325a1faeac9343a1300 |
| swift-configuration | 1.5.0 / 0b0c23215764302f7db752b079c024fbaff12e62 | 1.6.0 / 5c071d3a823f0e79f7eed4fe14f5bb8ee91fa669 |
| swift-nio | 2.105.2 / b003027fc38b649a43e9aad77c3d4e4a2c5b6997 | 2.106.0 / 7934ad32eaff7925ae07ec4eb1b06e7cfaabd0c8 |
| swift-nio-http2 | 1.46.0 / 0f3e54e29c944c2e835ad52159da7d9e1c94ac69 | 1.46.1 / bf446775a1683f5dc13240f56de2f9c55c299431 |

All five were absent in both 13-pin historical donor lockfiles. The observed 14 additions and three existing substitutions agree in identity with the expected canonical transition; the five added records above do not agree in version/revision. Root and consumer graphs must converge, not admit drift. Existing root target chosen as bounded replay policy, not a shipping/security approval. StdioServer schema 7 reports 27 remote entries and local packageRef with manifest name. Raw artifacts remain operator-held; no independent raw verification. No inference that resolution implies compilation/linkage.

## Exact v4 contract

Plan blob `cf546888f296f01a35b01834fc9cc1eb989ea551`, derived from six immutable lock blobs and root's three existing authorized changes; six manifest blobs now bound, with no manifest bytes changed. Existing 27-pin root target is unchanged. For first four packages 27 -> 27, three exact substitutions, zero additions. Each STDIO package 13 -> 27, 14 full exact added records, three exact substitutions (Crypto 4.5.2 -> 5.2.0, Collections 1.7.5 -> 1.6.0, Async Algorithms 1.1.7 -> 1.1.5), no removals. All six expected pin maps were statically constructed from their own preimages and compared for exact root equality. 134 baseline records, 162 target records, 18 substitutions, 28 additions, 116 unchanged baseline records. Every version, revision, kind and source location remains bound; exact Swift-JSON 1.11.0 maintained. The StdioFixture target is a candidate, not an observed result.

Retain R2 local identity helper and process ownership helpers unchanged. Add `sec04_graph_v4.py` (blob `b5c7121fa277538ad5b0220be74be6d7cfa90553`): pure expected-map, exact delta and seed-bytes functions. Launcher binds v4 plan/helper blobs and statically validates all six preimages/targets before execution. First four run native resolution from original preimages. Only the two named STDIO packages receive explicit canonical seed bytes derived from their own historical preimages and the already audited actual root map. Seed preserves the baseline originHash, does not fabricate a native originHash; records before/seed/after bytes and hashes. The native resolver must still return success, actual lock originHash must match the consumer manifest, final pin map must equal canonical root, locked dependency graph and checkout audit must pass. If SwiftPM selects any different record, fails to accept the seed, or cannot refresh the required originHash, HOLD. This qualifies seeded resolution, not reproduction of the unseeded STDIO selection. No lockfile is changed in this commit.

New `review_sec04_converged.py` (blob `8f29d694acba9110358af49804522d8b2b25f01d`) validates completed local envelope, exact pin delta, seed byte reproduction, source identities and tracked lock-only diff, six final hashes, exact process command receipts and stream hashes. Records graph/workspace hashes; does not independently replay actual checkout audits. Run on exact detached source and retained evidence. No upload, build, merge or admission.

## Local verification and limitations

32/32 v4 pure controls passed on exact new helper bytes in Python 3.13.5, using verbatim require/pins routines from the R2 helper in a local harness; R2's full 43 controls were witnessed natively in Run 003 and unchanged in source. 21/21 synthetic per-stage return-envelope controls passed using exact new reviewer/helper bytes and verbatim resolver blob/read_json routines in a local harness. Tests reject altered sources, revisions, extras, missing or tampered seed, incorrect delta and process receipt/stream inconsistencies. No full v4 native launcher, full six-stage reporter, SDK build or runtime was executed in the authoring environment. No claim of independent raw return verification.

## Run 004

Prior evidence retained; final free space reported 10127548416 bytes (9.43 GiB), below 10 GiB entry requirement. Prefer a separate adequately provisioned Ubuntu 24.04 x86_64 / Swift 6.4.2 host (recommend >=16 GiB free for resolution and subsequent separate build planning). Do not lower existing 10 GiB entry/4 GiB live guard; no deletion or cache reuse. Use fresh detached successor checkout and new sibling evidence directory. Run self-tests and read-only preflight; execute only in reserved exclusive host window. Re-run all six and return summary, lock pairs, two explicit seeds and 12 owned process receipts plus graph/workspace evidence. Terminal success remains resolution-only pending independent review. Product-level STDIO build/link isolation, BoringSSL split, X509 reachability/security, provenance and release gates remain HOLD.
