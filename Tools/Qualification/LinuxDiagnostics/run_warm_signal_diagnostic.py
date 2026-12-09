#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""One-shot LNX01 warm diagnostic on the completed run-002 build cache.

Extract this and the two exact consolidated-launcher modules into a new
directory. No fresh resolution, source patch, remote push or cleanup.
The clean detached SDK checkout is switched to the instrumented candidate.
The prior scratch/cache are mutable build inputs; all old receipts stay intact.
Operator must ensure exclusive use of that checkout and scratch/cache.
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
OLD = "b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e"
NEW = "c86ac4fca2fd2484921b38fad56781cd08ca280b"
NEW_TREE = "9ce5bc50d4c5f22a3875fd4cab210c3e8ef39cfa"
SDK = Path("/workspaces/rc1-diagnostic-source")
PRIOR = Path("/workspaces/rc1-linux-run-002")
OUT = Path("/workspaces/rc1-linux-run-003-signal")
SENTINEL = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
PROBE = "Tools/Qualification/LinuxDiagnostics/process_signal_probe.swift"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def blob(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def read_json(path):
    return json.loads(path.read_text())


def file_hashes(r):
    return {p.name: r.digest(p) for p in sorted(PRIOR.iterdir()) if p.is_file()}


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
    require(SDK.resolve(strict=True) == SDK and PRIOR.resolve(strict=True) == PRIOR,
            "unexpected source/run path")
    scratch, cache = PRIOR / "scratch", PRIOR / "cache"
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
    r.exact_source(SDK, env)
    detached = subprocess.run(["git", "-C", str(SDK), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "source must be detached")
    require(r.git(SDK, "rev-parse", NEW + "^{tree}", env=env) == NEW_TREE,
            "instrumented candidate unavailable or wrong")
    expected_delta = {
        "Docs/Release/Proposals/LINUX-HOSTED-QUALIFICATION.md",
        "Docs/Release/Proposals/linux-hosted-audit.py",
        "Docs/Release/Proposals/linux-hosted-qualification.yml.example",
        "Docs/Release/Proposals/linux-hosted-run.sh",
        "Tests/MCPHTTPTests/NativeListenerTests.swift",
        "Tools/Qualification/LinuxDiagnostics/LNX01-STREAM-TERMINATION.md",
        PROBE,
    }
    require(set(r.git(SDK, "diff", "--name-only", OLD, NEW, env=env).splitlines()) ==
            expected_delta, "unexpected source delta")
    prior = read_json(PRIOR / "summary.json")
    receipt = read_json(PRIOR / "diagnostic.json")
    preflight = read_json(PRIOR / "preflight.json")
    require(prior["status"] == "HOLD" and prior["test_exit"] == 1 and
            prior["pre_audit"] == prior["post_audit"] == SENTINEL and
            prior["named_test_pass_observed"] is False, "prior summary mismatch")
    require(preflight["sdk"] == OLD and preflight["tree"] == r.TREE and
            preflight["lock"] == r.LOCK and preflight["swift"] == swift and
            preflight["arch"] == "x86_64", "prior environment/source mismatch")
    require(receipt["exit"] == 1 and receipt["reason"] == "completed" and
            receipt["cleanup"] == "JOINED", "prior execution not joined")
    for stage in ("resolve", "graph-before", "graph-after", "diagnostic"):
        rec = read_json(PRIOR / (stage + ".json"))
        require(rec["reason"] == "completed" and rec["cleanup"] == "JOINED" and
                rec["exit"] == (1 if stage == "diagnostic" else 0), "prior stage not joined")
        for stream in ("stdout", "stderr"):
            require(r.digest(PRIOR / (stage + "." + stream)) == rec[stream + "_sha256"],
                    "prior stage log digest mismatch")
    require(receipt["stdout_sha256"] ==
            "349efe735963368c91838bd3d3364c44d697269768dee11b86b099b9c382b1b4" and
            receipt["stderr_sha256"] ==
            "69e5b931865fec6a34fddc92f6982be8fa86155defeaf0d291f7a4026f1d2633",
            "prior reported diagnostic digest mismatch")
    require(r.audit(SDK, scratch, PRIOR / "graph-after.stdout", env) == SENTINEL,
            "prior cached graph audit failed")
    original_hashes = file_hashes(r)
    probe_bytes = subprocess.check_output(["git", "-C", str(SDK), "show", NEW + ":" + PROBE],
                                          env=env, timeout=30)
    require(blob(probe_bytes) == "c6fbb760fc83b70a7dd509d76945465a3e8de23f",
            "probe blob mismatch")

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
              "network_isolated": False, "probe_exit": None, "test_exit": None,
              "pre_audit": "NOT_RUN", "post_audit": "NOT_RUN",
              "named_test_pass_observed": False}
    common = ["--package-path", str(SDK), "--scratch-path", str(scratch),
              "--cache-path", str(cache), "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]

    def stage(command, name, seconds):
        return r.run_owned(command, name, seconds, SDK, OUT, env)

    try:
        (OUT / "process_signal_probe.swift").write_bytes(probe_bytes)
        rc = stage(["swiftc", "-swift-version", "6", str(OUT / "process_signal_probe.swift"),
                    "-o", str(OUT / "probe")], "probe-build", 120)
        if rc:
            return 1
        result["probe_exit"] = stage([str(OUT / "probe")], "probe", 20)
        if result["probe_exit"] != 0 or "PASS_SIGNAL_MASK_MECHANISM_ONLY" not in (
                OUT / "probe.stdout").read_text().splitlines():
            return 1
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
                                                     "HTTPS_STREAM_STOP "))]
        import re
        result["named_test_pass_observed"] = bool(re.search(
            r"\bTest\s+" + r.TEST + r"\(\)\s+passed\b", output))
        if rc not in (75, 124, 130) and not r._cancelled and min(
                r.free(Path("/")), r.free(OUT.parent)) >= r.GUARD:
            if stage(graph, "graph-after", 300) == 0:
                result["post_audit"] = r.audit(SDK, scratch, OUT / "graph-after.stdout", env)
        if rc == 0 and result["named_test_pass_observed"] and not r._cancelled and (
                result["pre_audit"] == result["post_audit"] == SENTINEL):
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return rc if rc > 0 else 1
    finally:
        result["prior_receipts_unchanged"] = file_hashes(r) == original_hashes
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
