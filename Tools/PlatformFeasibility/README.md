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
