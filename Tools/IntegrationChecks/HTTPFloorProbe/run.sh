#!/bin/bash
# Static development control; no builds, network, source edits or cleanup.
set -u
set -o pipefail
if [ "$#" -ne 1 ]; then echo "usage: $0 NEW_OUTPUT_DIRECTORY" >&2; exit 2; fi
script_dir=$(cd "$(dirname "$0")" && pwd -P)
repo_root=$(git -C "$script_dir" rev-parse --show-toplevel) || exit 2
output=$1
if ! mkdir "$output"; then echo "Output directory must not already exist." >&2; exit 2; fi
output=$(cd "$output" && pwd -P)
cd "$repo_root" || exit 2
if [ "$(uname -s)" != Darwin ]; then echo "Darwin host required." >&2; exit 2; fi
sdk_path=$(xcrun --sdk macosx --show-sdk-path) || exit 2
module_path="$repo_root/.build/out/Products/Debug"
if [ ! -d "$module_path/NIOPosix.swiftmodule" ] || [ ! -d "$module_path/NIOSSL.swiftmodule" ] || [ ! -d "$module_path/NIOHTTPServer.swiftmodule" ] || [ ! -d "$module_path/HTTPAPIs.swiftmodule" ]; then
  echo "Existing root Debug modules are unavailable; this control does not build them." >&2; exit 2
fi
flags=()
for dir in \
  .build/checkouts/swift-atomics/Sources/_AtomicsShims/include \
  .build/checkouts/swift-nio/Sources/{CNIOAtomics,CNIODarwin,CNIOPosix,CNIOSHA1,CNIOLLHTTP,CNIOLinux,CNIOOpenBSD,CNIOFreeBSD,CNIOWindows,CNIOWASI}/include \
  .build/checkouts/swift-nio-ssl/Sources/CNIOBoringSSL/include \
  .build/out/Intermediates.noindex/GeneratedModuleMaps; do
  flags+=(-Xcc -I -Xcc "$repo_root/$dir")
done
{
  git rev-parse HEAD 'HEAD^{tree}' || exit 2
  git status --porcelain=v1 --untracked-files=no || exit 2
  swift --version || exit 2
  xcodebuild -version || exit 2
  sw_vers || exit 2
  uname -m || exit 2
  printf 'sdk=%s\n' "$sdk_path"
  shasum -a 256 Package.resolved || exit 2
  for dep in swift-nio swift-nio-ssl swift-atomics; do
    printf '%s ' "$dep"; git -C ".build/checkouts/$dep" rev-parse HEAD || exit 2
    git -C ".build/checkouts/$dep" status --porcelain=v1 --untracked-files=no || exit 2
  done
} > "$output/environment-before.txt" 2>&1
snapshot() {
  git rev-parse HEAD || return 1
  git status --porcelain=v1 --untracked-files=no || return 1
  git diff --binary | shasum -a 256 || return 1
  git diff --cached --binary | shasum -a 256 || return 1
  shasum -a 256 Package.resolved "$script_dir"/{nio,tls,httpserver,httpapis}.swift "$script_dir/run.sh" || return 1
  for dep in swift-nio swift-nio-ssl swift-atomics; do
    printf '%s ' "$dep"; git -C ".build/checkouts/$dep" rev-parse HEAD || return 1
    git -C ".build/checkouts/$dep" status --porcelain=v1 --untracked-files=no || return 1
    git -C ".build/checkouts/$dep" diff --binary | shasum -a 256 || return 1
    git -C ".build/checkouts/$dep" diff --cached --binary | shasum -a 256 || return 1
  done
  for module in NIOCore NIOPosix NIOHTTP1 NIOSSL NIOHTTPServer HTTPAPIs; do
    shasum -a 256 "$module_path/$module.swiftmodule/arm64-apple-macos.swiftmodule" || return 1
  done
}
snapshot > "$output/integrity-before.txt" 2>&1 || exit 2
failed=0
for sample in nio tls httpserver httpapis; do
  printf '%q ' swiftc -target arm64-apple-macosx15.0 -sdk "$sdk_path" -module-cache-path "$output/cache" -I "$module_path" "${flags[@]}" -typecheck "$script_dir/$sample.swift" >> "$output/commands.txt"
  printf '\n' >> "$output/commands.txt"
  if swiftc -target arm64-apple-macosx15.0 -sdk "$sdk_path" -module-cache-path "$output/cache" -I "$module_path" "${flags[@]}" -typecheck "$script_dir/$sample.swift" > "$output/$sample.stdout" 2> "$output/$sample.stderr"; then result=0; else result=$?; fi
  printf '%s\t%s\n' "$sample" "$result" >> "$output/exits.tsv"
  case "$sample:$result" in nio:0|tls:0|httpserver:1|httpapis:1) ;; *) failed=1;; esac
done
if [ -s "$output/nio.stderr" ] || [ -s "$output/tls.stderr" ]; then failed=1; fi
snapshot > "$output/integrity-after.txt" 2>&1 || exit 2
if ! cmp -s "$output/integrity-before.txt" "$output/integrity-after.txt"; then failed=1; fi
if ! grep -q "'NIOHTTPServer' is only available in macOS 27.0 or newer" "$output/httpserver.stderr"; then failed=1; fi
if ! grep -q "'NIOHTTPServerConfiguration' is only available in macOS 27.0 or newer" "$output/httpserver.stderr"; then failed=1; fi
if ! grep -q "'HTTPServerRequestHandler' is only available in macOS 26.0 or newer" "$output/httpapis.stderr"; then failed=1; fi
{
  git status --porcelain=v1 --untracked-files=no || exit 2
  shasum -a 256 Package.resolved || exit 2
  for dep in swift-nio swift-nio-ssl swift-atomics; do
    printf '%s ' "$dep"; git -C ".build/checkouts/$dep" rev-parse HEAD || exit 2
    git -C ".build/checkouts/$dep" status --porcelain=v1 --untracked-files=no || exit 2
  done
} > "$output/environment-after.txt" 2>&1
shasum -a 256 "$script_dir"/{nio,tls,httpserver,httpapis}.swift "$output"/*.stdout "$output"/*.stderr > "$output/digests.txt" || exit 2
if [ "$failed" -eq 0 ]; then echo "PASS_SCOPED: typecheck controls matched; no link or runtime claim"; else echo "HOLD: inspect individual exits and diagnostics" >&2; fi
exit "$failed"
