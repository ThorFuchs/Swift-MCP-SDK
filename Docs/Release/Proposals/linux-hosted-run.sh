#!/usr/bin/env bash
# REVIEW DRAFT: do not activate or run on a hosted runner without approval.
set -euo pipefail
: "${RUNNER_TEMP:?}" "${GITHUB_WORKSPACE:?}" "${RC1_EXPECTED_ARCH:?}"
readonly expected_sdk=b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e
readonly expected_tree=e0ec1ceaaa35c5d5c51924c62be00524aa19844e
readonly expected_lock=2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16
readonly image=swift@sha256:23d9b28ad97fb1cf1999edc3a0cb265ee915ed42299a9344e7173d5a6d2b05f4
readonly sdk="$GITHUB_WORKSPACE/sdk"
readonly auditor="$GITHUB_WORKSPACE/workflow-src/Docs/Release/Proposals/linux-hosted-audit.py"
readonly scratch="$RUNNER_TEMP/rc1-linux-scratch"
readonly marker="$RUNNER_TEMP/rc1-disk-guard-triggered"
readonly cname="rc1-lnx01-${GITHUB_RUN_ID:?}-${GITHUB_RUN_ATTEMPT:?}"
free_kib() { df -Pk / | awk 'NR==2 {print $4}'; }
fs_device() { df -Pk "$1" | awk 'NR==2 {print $1}'; }
docker_root=$(docker info --format '{{.DockerRootDir}}')
[ "$(fs_device "$docker_root")" = "$(fs_device /)" ]
[ "$(fs_device "$RUNNER_TEMP")" = "$(fs_device /)" ]
[ "$(fs_device "$GITHUB_WORKSPACE")" = "$(fs_device /)" ]
[ "$(uname -m)" = "$RC1_EXPECTED_ARCH" ]
[ "$(git -C "$sdk" rev-parse HEAD)" = "$expected_sdk" ]
[ "$(git -C "$sdk" rev-parse HEAD^{tree})" = "$expected_tree" ]
[ "$(sha256sum "$sdk/Package.resolved" | cut -d' ' -f1)" = "$expected_lock" ]
[ -z "$(git -C "$sdk" status --porcelain)" ]
[ "$(free_kib)" -ge 10485760 ] || { echo 'HOLD: insufficient space before image pull' >&2; exit 75; }
[ ! -e "$scratch" ] && [ ! -e "$marker" ]
mkdir "$scratch"
cat /etc/os-release
uname -a
docker version
df -Pk /
# Monitor a single owned subprocess; guard applies during pull, resolve and test.
run_guarded() {
  [ ! -e "$marker" ] || return 75
  [ "$(free_kib)" -ge 4194304 ] || { : > "$marker"; return 75; }
  "$@" &
  local child=$! status
  while kill -0 "$child" 2>/dev/null; do
    if [ "$(free_kib)" -lt 4194304 ]; then
      echo 'HOLD: 4 GiB disk guard triggered' >&2
      : > "$marker"
      docker stop --time 10 "$cname" >/dev/null 2>&1 || true
      kill -TERM "$child" 2>/dev/null || true
      break
    fi
    sleep 2
  done
  if wait "$child"; then status=0; else status=$?; fi
  [ ! -e "$marker" ] || return 75
  return "$status"
}
run_guarded docker pull "$image"
docker image inspect "$image" --format '{{.Id}} {{.Os}}/{{.Architecture}} {{json .RepoDigests}}'
[ "$(free_kib)" -ge 4194304 ]
common=(--rm --name "$cname" --cpus=2 --memory=6g --memory-swap=6g --user "$(id -u):$(id -g)" -e HOME=/tmp -e RC1_EXPECTED_ARCH="$RC1_EXPECTED_ARCH" -v "$sdk:/workspace:ro" -v "$scratch:/scratch" -v "$auditor:/audit.py:ro" -v /usr/bin/curl:/usr/bin/curl:ro --entrypoint /bin/bash "$image")
run_guarded docker run "${common[@]}" -c 'set -euo pipefail; test "$(uname -m)" = "$RC1_EXPECTED_ARCH"; cat /etc/os-release; swift --version; swift --version | grep -F "Swift version 6.4.2"; /usr/bin/curl --version; swift package --package-path /workspace --scratch-path /scratch --force-resolved-versions resolve; python3 /audit.py'
test_status=0
run_guarded docker run --network none "${common[@]}" -c 'set -euo pipefail; swift test --package-path /workspace --scratch-path /scratch --disable-automatic-resolution --jobs 2 --no-parallel --filter nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals' || test_status=$?
# Keep a test or guard failure even when the subsequent audit passes.
audit_status=0
run_guarded docker run --network none "${common[@]}" -c 'set -euo pipefail; python3 /audit.py' || audit_status=$?
df -Pk /
[ "$(sha256sum "$sdk/Package.resolved" | cut -d' ' -f1)" = "$expected_lock" ]
[ -z "$(git -C "$sdk" status --porcelain)" ]
[ "$test_status" -eq 0 ] || exit "$test_status"
[ "$audit_status" -eq 0 ] || exit "$audit_status"
