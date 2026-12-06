# U01 — Scaffold admission

Status: implemented on review branch; native Swift 6.4 qualification NOT_RUN.

## Why the initial manifest has no SDK libraries

The root Package.swift defines the agreed language/platform contract and one
temporary tooling executable, sdk-scaffold-check, which checks the recorded
inventories and planned contracts. No placeholder libraries, fabricated lock,
runtime SDK implementation or external dependency resolution. The 28 external
identities are a historical projection, not an admitted graph. U02 uses isolated
native resolution probes and only then records the actual resolved graph. An
unadmitted HTTP revision must never silently enter a shipping package.

## Native acceptance

On macOS ARM64 with Swift 6.4.2, use a fresh checkout of the exact PR commit.
No heavy runner overlap. Verify mounted storage and actual free space; no
arbitrary storage floor, no automatic cleanup. No need to resolve donor
packages to build the scaffold.

    set -e
    swift --version
    swift package dump-package > /tmp/mcp-sdk-u01-manifest.json
    swift build -c debug --product sdk-scaffold-check
    swift run -c debug --skip-build sdk-scaffold-check "$PWD"
    swift build -c release --product sdk-scaffold-check
    swift run -c release --skip-build sdk-scaffold-check "$PWD"

Repeat on admitted Ubuntu ARM64 and x86_64 lanes. Require exact head/tree,
Swift version, manifest JSON, exit codes, both positive markers, clean source.
Perform negative controls on disposable copies of JSON data: duplicate product,
missing product, wrong platform, wrong manifest blob, wrong control pin,
unplanned delta must each exit nonzero. The checker validates recorded metadata,
not Git content hashes or complete dependency resolution. Verify remote object
identity and backup/restore separately. No iOS application claims follow.

## Next U02

Choose explicit Ubuntu LTS and pinned Swift 6.4 image. Probe iOS consumer
resolution without swift-subprocess, then shared graph arms with only intended
deltas. Prove both HTTP optimized fixture links on the official versioned
backend before admitting it; preserve H3 historical failures. Do not replace
the qualified NIO graph or switch compiler backend silently. Preserve exact
manifest inputs, actual resolved checkout identities, raw logs, exit codes,
and independent external consumer. Only then import actual targets.

## CI

The [CI plan](CI-PLAN.md) records the final matrix. No automatic workflow is
activated yet, because this new private repository's runner registration and
permissions have not been admitted. A separate review must authorize runner
labels and workflow dispatch before execution.
