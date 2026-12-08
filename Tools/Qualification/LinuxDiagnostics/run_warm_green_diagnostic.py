#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""One-shot LNX01 GREEN attempt using the completed run-003 warm cache.

Run-002 scratch/cache are mutable intermediates; preserve both sets of prior
receipts. No fresh resolution, new dependency graph, push or cleanup.
The operator must ensure exclusive use of the detached checkout and cache.
"""
import hashlib
import json
import os
from pathlib import Path
import platform
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
OLD = "c86ac4fca2fd2484921b38fad56781cd08ca280b"
OLD_TREE = "9ce5bc50d4c5f22a3875fd4cab210c3e8ef39cfa"
NEW = "a64f5a093b7cb71b02c1566f5047bb0590121e5e"
NEW_TREE = "9222669eb60887d72afa12275835325902b6e567"
SDK = Path("/workspaces/rc1-diagnostic-source")
CACHE_RUN = Path("/workspaces/rc1-linux-run-002")
PRIOR = Path("/workspaces/rc1-linux-run-003-signal")
OUT = Path("/workspaces/rc1-linux-run-004-green")
SENTINEL = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def blob(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def read_json(path):
    return json.loads(path.read_text())


def file_hashes(r, directory):
    return {p.name: r.digest(p) for p in sorted(directory.iterdir()) if p.is_file()}


def main():
    require(sys.argv[1:] == ["--execute"], "explicit --execute required")
    require(blob((HERE / "rc1_diagnostic.py").read_bytes()) ==
            "ea792924b1c690c382795470fc9c9f7f7efdded3", "launcher blob mismatch")
    require(blob((HERE / "qualification_support.py").read_bytes()) ==
            "21ae112630b5e62d041b0c65a3f556742c32d3fb", "support blob mismatch")
    import rc1_diagnostic as r

    require(platform.system() == "Linux" and platform.machine() == "x86_64",
            "expected x86_64 Linux")
    os_release = Path("/etc/os-release").read_text()
    require('ID=ubuntu' in os_release.splitlines() and 'VERSION_ID="24.04"' in os_release.splitlines(),
            "expected Ubuntu 24.04")
    require(not OUT.exists(), "new run directory already exists")
    require(all(p.resolve(strict=True) == p for p in (SDK, PRIOR, CACHE_RUN)),
            "unexpected source/run path")
    scratch, cache = CACHE_RUN / "scratch", CACHE_RUN / "cache"
    require(all(p.resolve(strict=True) == p and p.is_dir() for p in (scratch, cache)),
            "missing or redirected prior scratch/cache")
    require(len({p.stat().st_dev for p in (SDK, scratch, cache, OUT.parent)}) == 1,
            "build-volume identity mismatch")
    require(min(r.free(Path("/")), r.free(OUT.parent)) >= 16 * r.GIB,
            "less than 16 GiB entry headroom")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"], "LANG": "C.UTF-8",
           "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    swift = r.read("swift", "--version", env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "toolchain mismatch")
    curl = r.read("/usr/bin/curl", "--version", env=env).splitlines()[0]
    r.SDK, r.TREE = OLD, OLD_TREE
    r.exact_source(SDK, env)
    detached = subprocess.run(["git", "-C", str(SDK), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "source must be detached")
    require(r.git(SDK, "rev-parse", NEW + "^{tree}", env=env) == NEW_TREE,
            "instrumented candidate unavailable or wrong")
    expected_delta = {
        "Tests/MCPHTTPTests/NativeListenerTests.swift",
        "Tools/Qualification/LinuxDiagnostics/LNX01-STREAM-TERMINATION.md",
        "Tools/Qualification/LinuxDiagnostics/run_warm_signal_diagnostic.py",
    }
    require(set(r.git(SDK, "diff", "--name-only", OLD, NEW, env=env).splitlines()) ==
            expected_delta, "unexpected source delta")
    prior = read_json(PRIOR / "summary.json")
    require(prior["status"] == "HOLD" and prior["test_exit"] == 1 and
            prior["pre_audit"] == prior["post_audit"] == SENTINEL and
            prior["named_test_pass_observed"] is False and
            prior["prior_receipts_unchanged"] is True and prior["probe_exit"] == 0,
            "prior summary mismatch")
    require(prior["sdk"] == OLD and prior["tree"] == OLD_TREE and
            prior["lock"] == r.LOCK and prior["swift"] == swift and
            prior["curl"] == curl, "prior environment/source mismatch")
    require(file_hashes(r, CACHE_RUN) == read_json(PRIOR / "predecessor-receipts.json"),
            "run 002 receipt inventory changed")
    for directory, stages in (
            (CACHE_RUN, ("resolve", "graph-before", "diagnostic", "graph-after")),
            (PRIOR, ("probe-build", "probe", "checkout", "graph-before", "diagnostic", "graph-after"))):
        for name in stages:
            rec = read_json(directory / (name + ".json"))
            require(rec["reason"] == "completed" and rec["cleanup"] == "JOINED" and
                    rec["exit"] == (1 if name == "diagnostic" else 0),
                    "predecessor stage not joined")
            for stream in ("stdout", "stderr"):
                require(r.digest(directory / (name + "." + stream)) == rec[stream + "_sha256"],
                        "predecessor stage log digest mismatch")
    require("PASS_SIGNAL_MASK_MECHANISM_ONLY" in (PRIOR / "probe.stdout").read_text().splitlines(),
            "prior mechanism control missing")
    red = (PRIOR / "diagnostic.stdout").read_text().splitlines()
    require(any(s.startswith("HTTPS_STREAM_SIGNAL phase=waitFailed ") and
                "ShdPnd=0000000000004000" in s and "SigBlk=fffffffe3bfbea27" in s for s in red),
            "prior causal RED marker missing")
    require(any(s.startswith("HTTPS_STREAM_STOP waitFailed ") and
                "childRunning=true stdoutEOF=false subscriptions=2 requests=2 connections=2 error=deadline" in s
                for s in red), "prior stop RED missing")
    require(r.audit(SDK, scratch, PRIOR / "graph-after.stdout", env) == SENTINEL,
            "prior cached graph audit failed")
    original_hashes = {str(d): file_hashes(r, d) for d in (CACHE_RUN, PRIOR)}

    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for name in ("home", "tmp"):
        (OUT / name).mkdir()
    env["HOME"], env["TMPDIR"] = str(OUT / "home"), str(OUT / "tmp")
    env["XDG_CACHE_HOME"] = str(cache)
    (OUT / "predecessor-receipts.json").write_text(json.dumps(original_hashes, indent=2) + "\n")
    result = {"status": "HOLD", "sdk": NEW, "tree": NEW_TREE, "lock": r.LOCK,
              "swift": swift, "curl": curl, "scratch_reused_from": "run-002",
              "network_isolated": False, "test_exit": None,
              "signal_reset_observed": False, "sigterm_exit_observed": False,
              "stop_joined_observed": False,
              "pre_audit": "NOT_RUN", "post_audit": "NOT_RUN",
              "named_test_pass_observed": False}
    common = ["--package-path", str(SDK), "--scratch-path", str(scratch),
              "--cache-path", str(cache), "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]

    def stage(command, name, seconds):
        return r.run_owned(command, name, seconds, SDK, OUT, env)

    try:
        if stage(["git", "-c", "core.hooksPath=/dev/null", "-C", str(SDK),
                  "switch", "--detach", NEW], "checkout", 60):
            return 1
        r.SDK, r.TREE = NEW, NEW_TREE
        r.exact_source(SDK, env)
        if stage(graph, "graph-before", 300):
            return 1
        result["pre_audit"] = r.audit(SDK, scratch, OUT / "graph-before.stdout", env)
        rc = stage(["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c", "debug",
                    "--filter", r.TEST], "diagnostic", 1800)
        result["test_exit"] = rc
        output = (OUT / "diagnostic.stdout").read_text(errors="replace")
        result["signal_markers"] = [s for s in output.splitlines()
                                    if s.startswith(("HTTPS_STREAM_LAUNCH ", "HTTPS_STREAM_SIGNAL ",
                                                     "HTTPS_STREAM_STOP ", "HTTPS_STREAM_EXIT "))]
        import re
        markers = result["signal_markers"]
        before = [s for s in markers if s.startswith("HTTPS_STREAM_SIGNAL phase=beforeStop ")]
        if len(before) == 1 and "Name=curl " in before[0] and "childRunning=true" in before[0]:
            blocked = re.search(r"\bSigBlk=([0-9a-fA-F]+)\b", before[0])
            ignored = re.search(r"\bSigIgn=([0-9a-fA-F]+)\b", before[0])
            result["signal_reset_observed"] = bool(blocked and ignored and
                not (int(blocked.group(1), 16) & 0x4000) and
                not (int(ignored.group(1), 16) & 0x4000))
        result["sigterm_exit_observed"] = markers.count("HTTPS_STREAM_EXIT reason=1 exit=15") == 1
        result["stop_joined_observed"] = (
            sum(s.startswith("HTTPS_STREAM_STOP joined ") and
                "childRunning=false stdoutEOF=true subscriptions=1 " in s for s in markers) == 1
            and not any(s.startswith("HTTPS_STREAM_STOP waitFailed ") for s in markers))
        result["named_test_pass_observed"] = bool(re.search(
            r"\bTest\s+" + r.TEST + r"\(\)\s+passed\b", output))
        if rc not in (75, 124, 130) and not r._cancelled and min(
                r.free(Path("/")), r.free(OUT.parent)) >= r.GUARD:
            if stage(graph, "graph-after", 300) == 0:
                result["post_audit"] = r.audit(SDK, scratch, OUT / "graph-after.stdout", env)
        if rc == 0 and result["named_test_pass_observed"] and not r._cancelled and (
                result["pre_audit"] == result["post_audit"] == SENTINEL) and all(
                result[k] for k in ("signal_reset_observed", "sigterm_exit_observed", "stop_joined_observed")):
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return rc if rc > 0 else 1
    finally:
        result["prior_receipts_unchanged"] = {str(d): file_hashes(r, d) for d in (CACHE_RUN, PRIOR)} == original_hashes
        if not result["prior_receipts_unchanged"]:
            result["status"] = "INTEGRITY_FAIL"
        (OUT / "summary.json").write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, indent=2))
        require(result["prior_receipts_unchanged"], "prior top-level receipts changed")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        print("HOLD:", type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
