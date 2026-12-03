# U02.1 — first independent platform consumers

Status: PREPARED / NOT NATIVE EXECUTED. Base 9a7b76bf8470480b4bb87757ed37c9129a12b77f.
This is a non-production feasibility probe for PA01/PA02/PW00; U00-B
evidence custody and U01 still precede actual transplantation. No SDK runtime
targets are added. The four native RC1 profiles and 20-product roadmap stay.

Three independent consumers are generated under an explicitly chosen private
new output directory. Their subject package is assembled from byte-identical
donor source targets and frozen resources using U00-A's map and path/blob
inventories. It has a generated diagnostic manifest, not the actual release
manifest. No donor Git ref or file is modified. No upstream dependency patch.

- GraphProbe: resolve the full 21-target/19-product subject and reduced
  eight-target native subject with identical seven selected consumer products;
  also resolve two-target wire subject. All external direct dependencies are
  exact released versions, all actual resolved transitive checkout HEADs,
  trees and lockfiles recorded. Scope is resolution, not build/link.
- FloorProbe: actual seven native products, macOS 15 / iOS 18 device and
  simulator Debug/Release link, load commands and binary hashes. Run 14
  construction/schema witnesses on the actual current Mac only. No listener,
  network or real credentials; no claim of execution on macOS 15/iOS 18.
  Run mobile closure first; full-graph floor variant is a separate
  experiment, not an automatic duplicate heavy run.
- WasmProbe: wire closure, actual matching Swift.org 6.4.2 full-language
  WASI compiler/SDK and Node 26.5.0 / WasmKit 0.3.1, Debug/Release link and
  nine public wire witnesses on each host, explicit resource-grant and
  missing-resource controls, actual import inventory. Private schema adapter
  compiled separately, not exported. A resource trap or unavailable API is
  a useful RED, not permission to hide the failure. No browser claim.

Baseline official candidate pins include JSON 1.10.0, SQLite 1.2.0,
Collections 1.6.0 and HTTP backend 0.5.0. Existing H3 graph/link risks
remain. NIO 2.105.2 here is strictly compile/link diagnostic baseline;
no H1.4 runtime or shipping graph implied. Conflicts are recorded without
automatic dependency fallback. SDK is not released: local path consumer
cannot satisfy final versioned SDK consumer admission. Real resolved graph
depends on available transitive versions; record every actual lock/checkout.
The runner binds direct pin identities, not arbitrary future transitive
version selection. Re-read all copied source bytes/modes, manifests and probe bytes after execution, including a failed attempt. No global installation/config changes. Use existing Git
credentials (not printed by runner). Private logs remain on selected host;
review JSON and archive contain source/ref/pin metadata and test markers,
not raw credential-bearing logs. Review before sharing. Missing required
stage, resource, build, witness or resolver result remains HOLD. No fallback
to skipping or modifying production code. Normal missing prerequisite can
produce HOLD metadata after output creation; a killed process/disk failure
may prevent archive creation. Keep all workspaces.

Run from exact clean SDK candidate with Python 3.9+ (walrus syntax supported),
Git and Swift 6.4.2. No arbitrary storage floor; inspect free space and run
one heavy lane at a time, not concurrently with existing H1.4 CI. For graph
and floor use Apple Swift 6.4.2/Xcode 27.2 (floor enforced); WASI uses
matching Swift.org 6.4.2 plus already installed SDK and runtimes.
Supply the SDK archive optionally to independently hash the archive, not
to claim the installed bytes were verified. Never install automatically.

```bash
python3 -I -B Tools/PlatformFeasibility/run.py --selftest
python3 -I -B Tools/PlatformFeasibility/run.py --lane graph \
  --expected-commit "$(git rev-parse HEAD)" --output /existing/private/u02-graph-new
```

Then repeat with `--lane floor --variant mobile` and `--lane wasm` in
separate new directories on appropriate hosts. Floor `--variant full`
is separate after reviewing initial evidence. Review receipt and exact
stages, check actual Mach-O floor and source/lockfile provenance before
any admission. The graph generator's selftest is static, not a Swift
build. All native and WASI results currently pending. No merges or tags.


## R2 — scope exact requirements to the actual subject

R1 archive SHA-256 db58c9c42ab88f0b4f1467380b22a6bf539304c61ce224b10fff1d2d9c619046:
all three resolve/show-dependencies stages exited 0; full (28 pins) and
wire (3 pins) passed their resolution-only gates. Mobile stopped at
`direct pin drift: swift-system`. The mobile manifest does not declare
swift-system; it is a transitive package in that graph. R1 incorrectly
enforced the full-graph exact requirement on it. The actual mobile lock
and checkout ledger were not returned; the specific version/revision/URL
difference remains unknown. Preserve the original workspace.

R2 does not change any donor source, generated manifest, package requirement,
or expected direct pin. It verifies all actual locked checkouts and scopes
exact URL/version/revision checks to the generated variant's direct
declarations (14 full, 8 mobile, 2 wire). An undeclared transitive difference
from the catalog is recorded, not silently discarded and not admitted as
a release pin. Missing/changed direct pins and dirty/mismatched or non-versioned
checkouts still HOLD. Safe lock and observed checkout metadata are retained
before final pin-policy verdict; raw logs stay private. The new synthetic
selftest exercises both roles for swift-system and direct/missing/URL controls.

Run only the remaining mobile variant in a new private workspace:

```bash
python3 -I -B Tools/PlatformFeasibility/run.py --selftest
python3 -I -B Tools/PlatformFeasibility/run.py --lane graph --graph-variant mobile \
  --expected-commit "$(git rev-parse HEAD)" --output /existing/private/u02-mobile-r2-new
```

This returns a scope-specific receipt, not a fresh 3/3 result. Prior
full/wire receipts remain bound to R1. Floor and WASI are separate lanes;
the production graph, native minimum OS runtime and final release remain
unadmitted. No native build or R2 selftest has been run in the editing
session.


## R2 — Mobile graph result (2026-11-30)

Return archive SHA-256 `e6494b250e44369dce8fa6adedb8f0db8abbc0a7b47f7faf20af28f10ef5c3c4`
(15,065 bytes; nine regular members; eight payload entries in the SHA256
manifest, all eight verified). Exact source `dedefa06fc906a95df37210b37071ab6f1c4e35f`,
tree `4772f8979ffae517f6d7ba187a5d35fbefae2ad7`, Darwin ARM64,
Apple Swift 6.4.2 targeting macOS 27.3.

- `dump-package`, `resolve`, and `show-dependencies`: 3/3 exit 0.
- Eight declared exact direct requirements: all present, exact version,
  revision and public URL; zero direct mismatches.
- 25 versioned transitive/direct pins: 25/25 corresponding checkouts present,
  clean and at the lockfile revision.
- 100/100 source inventory entries; source recheck PASS.
- No `swift-subprocess` or `swift-sqlite` in the resolved graph. Native
  networking remains expected: SwiftNIO, AsyncHTTPClient and
  swift-http-server 0.5.0 are present.
- The only reference delta is transitive `swift-system` 1.9.0 versus the
  full-graph catalog's 1.8.1. It is not a direct Mobile requirement and is
  retained as the exact observed versioned lock entry, not forcibly pinned.
  Its inspected Package.swift sets no package platform list by default;
  macOS/iOS 26 package floors are conditional on `SYSTEM_ABI_STABLE`.
  This does not constitute a compile/link or minimum-OS runtime proof.
- Stage receipt has eight commands, all exit 0. Raw logs remain private on
  Studio; archive contains stage names, exit codes, byte counts and hashes,
  not the log bodies. The selftest runs before stages; its stdout was not
  separately archived.

Status: `PASS_RESOLUTION_ONLY`, diagnostic graph only. No source compile,
link, iOS 18 execution, macOS 15 execution, HTTP runtime, WASI or browser
admission. Next: static review of FloorProbe, then PA04 mobile cross-link
and current-Mac witnesses. Keep minimum-runtime execution separate.
