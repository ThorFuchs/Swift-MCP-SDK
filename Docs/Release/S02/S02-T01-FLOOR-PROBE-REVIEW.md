# S02-T01 static FloorProbe review and PA04/PA05 run preparation

**Class** `CODEX_READY + REVIEW_REQUIRED`. **Disposition** Static review complete. Floor, minimum-runtime, native HTTP, and WASI execution remain `NOT_RUN`. Native preparation uses this report plus the versioned runner contract. [SDK PR #8](https://github.com/ThorFuchs/Swift-MCP-SDK/pull/8)

| Input | Commit | Tree |
|---|---|---|
| U02.1 probe review | `fd6b52b6fe1920a2fd1860e69471e5682a072e62` | `a71468c8be22ea4317203fefdeb2629ea18d0935` |
| Graph R1 historical execution | `e3e0b32fbb5c350ba860687898b9cfb26624d98e` | `6661871082ada8b65b43baf72be1b03d24bed6e8` |
| Mobile Graph R2 execution | `dedefa06fc906a95df37210b37071ab6f1c4e35f` | `4772f8979ffae517f6d7ba187a5d35fbefae2ad7` |
| Conserved Core source | `1b44c3c91d9f1ce128401e3ba2679555c11ab700` | `0e48f0d522a45115f7acfa6b38c45d0742ffa082` |
| Conserved HTTP source | `2cbedd510b15f510c24373ea45ca4fc9cf754cbe` | `fabf6c96283058dad4fc9cae4667d0b73966dba1` |

## Graph disposition

R1 remains resolution-only PASS for full and wire, with the original mobile policy HOLD retained. R2 holds all eight declared direct requirements to exact URL, version and revision. It resolves 25 clean versioned checkouts and preserves 100 source entries. `swift-system` 1.9.0 is a **transitive observation** on that graph. The full graph declares it exactly at 1.8.1. Preserve the observed R2 lock, checkout tree and differing role. A later floor workspace resolves again and may select new transitives. Compare against R2's actual graph and disclose any delta before carrying forward its result. Keep `swift-subprocess` and SQLite out of the reduced mobile graph. [Pinned R1 and R2 review](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Docs/Release/U02.1-PLATFORM-FEASIBILITY.md)

The reduced diagnostic subject closes eight targets, including the private schema adapter, and exposes the seven selected products. Its independent consumer uses a path to the generated subject and directly imports JSON. Both manifests use tools 6.4, language mode 6 and macOS 15/iOS 18. The full subject separately carries 21 targets and 19 donor public products, and the wire subject carries two targets. Distribution must be decided after real versioned consumer isolation evidence. [Probe manifest generator](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Tools/PlatformFeasibility/run.py) · [Probe plan](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/fd6b52b6fe1920a2fd1860e69471e5682a072e62/Tools/PlatformFeasibility/plan.json)

## PA04/PA05 review conditions

| Finding | Required before using the witness for admission |
|---|---|
| Floor runner records `otool -l` output and requested triples. The collected data is sufficient for review, but its PASS marker does not parse the actual Mach-O floor. | Independently confirm the arm64 architecture, destination platform and minimum OS from the linked binary for each of the six legs. Require macOS 15.0, iOS device 18.0 and iOS simulator 18.0 respectively. Preserve SDK build identity and actual load command results. |
| Floor uses one macOS process in each configuration and bundles all seven public product imports in one executable. | Attribute combined link/constructibility only. Current-Mac witnesses prove five local construction operations and nine wire/schema operations. Separate external/product-specific consumers, real listener, TLS/OAuth exchange, deployment profiles and minimum runtime remain independent. |
| Per-stage checkout/pin maps are compared, and each actual lock is saved. The equality assertion compares normalized pin records. | Independently compare full `Package.resolved` bytes before and after each leg, including optional metadata; log exact differences and disposition. Require source recheck and exit status. |
| The common wire `budget_failure` helper accepts any thrown error from the tiny-budget call. | Preserve it as a generic negative witness. For a budget-specific claim, first pin the actual typed error/diagnostic and add a wrong-error rejection control on a new probe review branch. |
| Official `swift-http-server` 0.5.0 is a diagnostic exact requirement here. Floor does not link the real optimized server fixture. | If Floor experiences H3's link failure, retain its raw exit and affected leg. A floor success still leaves H3 open. H1.4 local NIO revert evidence remains a separate diagnostic. |

## Operator run packet

Entry is admitted S01 or an explicit Control Tower-approved narrower diagnostic and a reserved physical host with authorized tools and output path. Use the clean exact probe checkout above or a separately reviewed successor, full compiler version, Darwin ARM64, Xcode 27.2 and actual SDK identities. Record volume, available bytes and build/runner activity. Keep stage logs, commands and exits. Execute only the mobile floor lane first. A full floor run needs a separate scope decision.

```sh
git rev-parse HEAD 'HEAD^{tree}'
git status --porcelain=v1 --untracked-files=all
python3 -I -B Tools/PlatformFeasibility/run.py --selftest
python3 -I -B Tools/PlatformFeasibility/run.py --lane floor --variant mobile \
  --expected-commit fd6b52b6fe1920a2fd1860e69471e5682a072e62 \
  --output /existing/operator-approved/private-output-new
```

| Destination | Required legs | Additional receipt |
|---|---|---|
| macOS ARM64 15.0 link target | Debug and Release | Actual floor from Mach-O, plus both current host executions of the 14 named witnesses and terminal marker |
| iOS ARM64 18.0 device link target | Debug and Release | Actual device platform/floor and binary identities |
| iOS ARM64 18.0 simulator link target | Debug and Release | Actual simulator platform/floor and binary identities |

Named current host witnesses are `exact_integer`, `scalar_identity`, `invalid_id`, `header_declaration`, `frozen_resource`, `corrupt_schema`, `schema_positive`, `schema_negative`, `budget_failure`, `core_server`, `http_client`, `http_server`, `server_authorization` and `client_token_store`. Require distinct names in both configurations and exactly one `FLOOR_PROBE_PASS cases=14` marker per execution. Keep warnings and skipped stages. Any failure or changed graph without disposition remains HOLD. Preserve private log bodies at source and return the metadata archive identity.

## Next controls

The [read-only receipt checker](check-floor-receipts.py) verifies the exact six linked binaries, their runner-recorded SHA-256, arm64 Mach-O platform/minimum, lock-byte equality, checkout-map equality, zero exits and both current-Mac witness sets. It checks hashes for the metadata members it uses and refuses duplicate, missing or relabeled legs. Its scope is the exact pinned mobile FloorProbe. Review the raw runner warnings, actual SDK identities, R2 delta, host preflight and disposition separately. The checker emits no runtime or shipping-graph admission.

Run the checker after the operator obtains a FloorProbe return:

```sh
python3 -B Docs/Release/S02/check-floor-receipts.py \
  --review /operator-selected/return/review \
  --binaries /operator-selected/private-binary-map.json
```

The binary map is a JSON object mapping `floor-mobile-{macos,ios-device,ios-simulator}-{debug,release}` to six separately retained binary paths. The checker reads the binaries and never executes them. The synthetic suite runs with `python3 -B Docs/Release/S02/test-check-floor-receipts.py`. Actual minimum OS witness tests, the Ubuntu image and architecture lanes, and W0 each retain their own prepared/native boundaries. W0 still requires official Swift.org SDK identity, Node and WasmKit execution and resource grant/missing-resource controls, with no browser support claim.

**Checks** Read-only source review and independent static verification of exact graph inputs, target closure, direct pin roles and named witness inventories. Ten synthetic checker controls passed on Python 3.9.6/Darwin ARM64. No Swift compiler, SwiftPM resolution, linking, runtime, native dispatch or operator archive access.
