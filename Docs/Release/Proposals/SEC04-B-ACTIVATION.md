# SEC04-B — official NIOSSL 2.38.1 activation

**SOURCE_ACTIVATED / RESOLUTION_NOT_RUN / SECURITY_HOLD / RC1_HOLD.**

Parent `b943a2df7802f1a624a20fd7022d03b880db1b7f`. Maintainer continuation authorizes the previously prepared SEC04-B experiment, not release or risk acceptance. Apply exactly the previously prepared one-line NIOSSL floor change (2.37.2 -> 2.38.1) to root Package.swift. Retain all six historical lock preimages, the exact Swift-JSON 1.11.0 revision, existing Crypto 5.2.0 and Extras 1.35.4 manifest changes and every other manifest declaration. New root manifest Git blob `85c8fb9e79cf7a825bafe2b682ce94eb78a76030`; v3 graph plan Git blob `c29e3f5c41ed544bd73ca345db88150f9b4331aa`. The resolver launcher binds that exact plan, unchanged contract/helper blobs, toolchain, source, paths, preimages, pin inventories and actual checkout audits. It does not force lock updates or build/test.

## Exact delta contract

| Package lock | Pin count | Intended changes |
|---|---:|---|
| Package.resolved | 27 | Crypto, Extras, NIOSSL |
| Tools/Conformance/SwiftFixture/Package.resolved | 27 | Crypto, Extras, NIOSSL |
| Examples/HTTPServer/Package.resolved | 27 | Crypto, Extras, NIOSSL |
| Examples/InProcessClient/Package.resolved | 27 | Crypto, Extras, NIOSSL |
| Examples/StdioServer/Package.resolved | 13 | Crypto |
| Tools/StdioFixture/Package.resolved | 13 | Crypto |

NIOSSL 2.37.6 revision `15e0b9e495786807272dd4891fa4bac76aa43034` -> official 2.38.1 revision `ed3f2e75492a4a9349119cfab0a9d3d8121b18f2` in four full graphs only. No SSL pin added to either 13-pin STDIO graph. All six baseline locks were fetched by parent commit and checked against plan blob identities, pin counts, exact Swift-JSON revision, four-versus-two distribution and NIOSSL presence/state. This is static input validation, not native execution or proof of resolution. Existing 19 isolated contract controls belong to predecessor; no new native control result is claimed here.

## Retained release closure register (source-bound)

| Workstream | Current evidence | Remaining mandatory review/qualification |
|---|---|---|
| IC01 | Integrated source | Review exact cumulative final API and core qualification |
| IC02 | #54 Tasks retention/authority source | Review policy bounds and native focused and full regressions |
| IC03 | #54 write-deadline source | Actual H4 overlap and physical head/static/body pressure, native tests |
| IC04 | #55 Swift-JSON 1.11.0 source activation | Actual exact graph; five-function/15-case integer wire gate; rebuild fixtures |
| IC05 | #54 strict HTTP response media type | Native HTTP client integration and recovery |
| IC06 | #54 standalone consumer, #56 Apple seam probes | Actual graph/consumer runtime, signed Apple browser/Keychain, Foundation Models fidelity/device and platform proofs |
| IC07 | #57 plus SEC04-B source | Six-lock resolution and independent review, BoringSSL split, X509, dependency provenance/NOTICE/SBOM, actual link/security admission |
| P05 R6-B | Run 005 29 functions / 34 minimum cases on old source, operator return pending independent review | Raw archive verification; R6-A sampling authority; fresh source-bound fixture replay; full Debug/Release and conformance |

All rows remain open for final qualification. No measured denominator for 99.9% completion. Do not copy previous P05 receipts to successor source. IC06 probe packages have separate graph/qualification scope; neither 27-pin nor 13-pin resolution qualifies their Apple APIs. Crypto's independent BoringSSL snapshot predates the fix: the NIOSSL update is not a clearance of Crypto. Certificates remains at historical pin pending applicability review. No new dependency changes authorized.

## Exact native handoff

Use a new dedicated detached checkout of the reviewed successor commit/tree, on Ubuntu 24.04 x86_64 / Swift 6.4.2. The directory must be clean; the run directory must be a non-existent absolute sibling with existing parent, outside checkout. Run read-only first:

```bash
python3 -B "$SDK/Tools/Qualification/Security/resolve_sec04_converged.py" --self-test
python3 -B "$SDK/Tools/Qualification/Security/resolve_sec04_converged.py" \
  --sdk "$SDK" --run-dir "$RUN" --commit "$COMMIT" --tree "$TREE"
```

Only after preflight and explicitly reserved exclusive host window, repeat the second command with `--execute --host-window-confirmed`. Return summary.json, six before/after lock byte pairs, graph/workspace and process receipts for review; do not commit generated locks or build before review. Existing 10 GiB entry/4 GiB live guard unchanged. Any extra pin, unexpected graph, missing receipt, or native failure is HOLD. A successful six-package resolution is only RESOLUTION_ONLY_PENDING_REVIEW. No release, CI dispatch, main merge, risk acceptance or security admission.
