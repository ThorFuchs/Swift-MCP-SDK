# Isolated helper controls (not SDK qualification)

Run separately from a clean SDK checkout on a Swift compiler supporting Swift 6 and Synchronization. These harnesses were executed with Swift 6.2.1 Linux x86_64. Compile only the named helper and its harness into a temporary directory, never a shipping product.

```bash
set -euo pipefail
out="$(mktemp -d)"
for mode in debug optimized; do
  opts=()
  if [ "$mode" = optimized ]; then opts=(-O); fi
  swiftc -swift-version 6 -parse-as-library "${opts[@]}" Sources/MCPHTTP/HTTPWriteDeadline.swift Tools/Qualification/PowerWave/DeadlineHarness.swift -o "$out/deadline-$mode"
  "$out/deadline-$mode"
  swiftc -swift-version 6 -parse-as-library "${opts[@]}" Sources/MCPTasksClient/TaskRetentionLedger.swift Tools/Qualification/PowerWave/RetentionHarness.swift -o "$out/retention-$mode"
  "$out/retention-$mode"
  swiftc -swift-version 6 -parse-as-library "${opts[@]}" Sources/MCPHTTPClient/HTTPResponseMediaType.swift Tools/Qualification/PowerWave/MediaHarness.swift -o "$out/media-$mode"
  "$out/media-$mode"
done
```

Expected per mode: 128 deadline controls, 480 retention checks, 22 media-type controls. These assertions are not counts of native SDK test functions. See Docs/Migration/RC1/ImplementationPowerWave-2026-12-10.md for source and qualification boundaries.
