#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Run 002: test-only successor after the native Loopback Protected compile RED.

Read-only preflight by default. With explicit --execute, reuse Run 001's
scratch/cache exclusively at the same detached source path. Original top-level
receipts are immutable; build intermediates are mutable working data.
No new resolution, source patch, remote push, cleanup, upload or workflow.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
OLD = "181a2dfaddecfe9e28b87be6681c2e6243123040"
OLD_TREE = "5de647c9ade08705f364925f525ae23f324c8a3c"
NEW = "20cecb85a0d8e3112e2176a92f8cfaa2366e6eab"
NEW_TREE = "0cdbe7493b7109a34b74b1620e8fe587ccc16301"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
ROOT = Path("/workspaces")
SDK = ROOT / "rc1-loopback-feature-001-source"
PRIOR = ROOT / "rc1-loopback-feature-001-debug"
OUT = ROOT / "rc1-loopback-feature-002-debug"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
DELTA = {
    "Tests/MCPHTTPClientTests/LoopbackProtectedTests.swift",
    "Docs/Release/Proposals/LOOPBACK-BEARER-QUALIFICATION.md",
}
RED_STDOUT = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
RED_STDERR = "57a030dbba8abff9415a0abbf389408d2c0764e31809f4bc08c685a923517673"


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def blob(path):
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def read_json(path):
    def unique(pairs):
        result = {}
        for k, v in pairs:
            require(k not in result, "duplicate JSON key")
            result[k] = v
        return result
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def inventory(r, directory):
    result = {}
    for p in sorted(directory.iterdir()):
        require(not p.is_symlink(), "unexpected prior receipt symlink")
        if p.is_file():
            result[p.name] = r.digest(p)
        else:
            require(p.is_dir(), "unexpected prior receipt entry")
    return result


def verified_receipt(r, directory, name, command, expected_exit):
    rec = read_json(directory / (name + ".json"))
    require(rec["stage"] == name and rec["command"] == command and
            rec["exit"] == expected_exit and rec["reason"] == "completed" and
            rec["cleanup"] == "JOINED" and rec["error_type"] is None and
            rec["minimum_sampled_free_bytes"] >= r.GUARD,
            "stage receipt mismatch: " + name)
    for stream in ("stdout", "stderr"):
        require(r.digest(directory / (name + "." + stream)) == rec[stream + "_sha256"],
                "stage log digest mismatch: " + name + "." + stream)
    return rec


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    for name, expected in {
        "rc1_diagnostic.py": "ea792924b1c690c382795470fc9c9f7f7efdded3",
        "qualification_support.py": "21ae112630b5e62d041b0c65a3f556742c32d3fb",
        "run_loopback_bearer.py": "57a98194622108e94c50ca6fad4e0f5252e1ba80",
    }.items():
        require(blob(HERE / name) == expected, "helper blob mismatch: " + name)
    import rc1_diagnostic as r
    import run_loopback_bearer as classifier

    require(platform.system() == "Linux" and platform.machine() == "x86_64",
            "expected native x86_64 Linux")
    distro = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines()
                  if "=" in line and not line.startswith("#"))
    require(distro.get("ID", "").strip('"') == "ubuntu" and
            distro.get("VERSION_ID", "").strip('"') == "24.04", "Ubuntu 24.04 required")
    scratch, cache = PRIOR / "scratch", PRIOR / "cache"
    require(all(p.resolve(strict=True) == p and p.is_dir()
                for p in (ROOT, SDK, PRIOR, scratch, cache)), "unexpected source/run/cache path")
    require(not OUT.exists() and not OUT.is_symlink(), "Run 002 directory must be new")
    require(len({p.stat().st_dev for p in (SDK, scratch, cache, ROOT)}) == 1,
            "build-volume identity mismatch")
    require(min(r.free(Path("/")), r.free(SDK), r.free(ROOT)) >= 16 * r.GIB,
            "less than 16 GiB entry headroom")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"],
           "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0",
           "GIT_OPTIONAL_LOCKS": "0", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    swift = r.read("swift", "--version", env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "toolchain mismatch")
    r.SDK, r.TREE, r.LOCK = OLD, OLD_TREE, LOCK
    r.exact_source(SDK, env)
    detached = subprocess.run(["git", "-C", str(SDK), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "source must be detached")
    require(r.git(SDK, "rev-parse", NEW + "^", env=env) == OLD and
            r.git(SDK, "rev-parse", NEW + "^{tree}", env=env) == NEW_TREE,
            "successor identity mismatch")
    require(set(r.git(SDK, "diff", "--name-only", OLD, NEW, env=env).splitlines()) == DELTA,
            "unexpected source delta")
    original = inventory(r, PRIOR)
    prior = read_json(PRIOR / "summary.json")
    require(prior["status"] == "HOLD" and prior["sdk"] == OLD and
            prior["tree"] == OLD_TREE and prior["lock"] == LOCK and
            prior["arch"] == "x86_64" and prior["swift"] == swift and
            prior["configuration"] == "debug" and prior["network_isolated"] is False and
            prior["test_exit"] == 1 and prior["pre_audit"] == prior["post_audit"] == AUDIT,
            "Run 001 summary mismatch")
    expected_names = set(classifier.EXPECTED)
    classification = prior["classification"]
    require(set(classification["named_pass"]) == expected_names and
            all(v is False for v in classification["named_pass"].values()) and
            classification["one_run"] is False and classification["aggregate"] is False and
            classification["clean"] is False, "Run 001 is not the recorded compile RED")
    common = ["--package-path", str(SDK), "--scratch-path", str(scratch),
              "--cache-path", str(cache)]
    graph = ["swift", "package", *common, "--disable-automatic-resolution",
             "show-dependencies", "--format", "json"]
    old_test = ["swift", "test", *common, "--disable-automatic-resolution", "--jobs", "2",
                "--no-parallel", "-c", "debug", "--filter", "LoopbackProtectedCases"]
    verified_receipt(r, PRIOR, "resolve",
                     ["swift", "package", *common, "--force-resolved-versions", "resolve"], 0)
    verified_receipt(r, PRIOR, "graph-before", graph, 0)
    red = verified_receipt(r, PRIOR, "loopback-bearer", old_test, 1)
    verified_receipt(r, PRIOR, "graph-after", graph, 0)
    require(red["stdout_sha256"] == RED_STDOUT and red["stderr_sha256"] == RED_STDERR,
            "reported native RED log hashes differ")
    raw_red = (PRIOR / "loopback-bearer.stderr").read_text(errors="replace")
    require("LoopbackProtectedTests.swift" in raw_red and
            "errors thrown from here are not handled" in raw_red and
            "error: Build failed" in raw_red, "native RED diagnostic missing")
    require(r.audit(SDK, scratch, PRIOR / "graph-after.stdout", env) == AUDIT,
            "historical cached graph no longer matches")
    require(inventory(r, PRIOR) == original, "prior top-level receipts changed in preflight")
    classifier.self_test()
    preflight = {"status": "READY_TO_ATTEMPT_NOT_QUALIFIED",
                 "sdk": NEW, "tree": NEW_TREE, "lock": LOCK,
                 "predecessor_sdk": OLD, "predecessor_tree": OLD_TREE,
                 "prior_summary_sha256": original["summary.json"],
                 "verified_prior_stage_log_pairs": 4,
                 "prior_cached_graph_audit": AUDIT,
                 "arch": "x86_64", "swift": swift, "configuration": "debug",
                 "network_isolated": False, "scratch_reused_from": PRIOR.name,
                 "build_free_bytes": r.free(ROOT)}
    print(json.dumps(preflight, indent=2))
    if not args.execute:
        return 0
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for name in ("home", "tmp"):
        (OUT / name).mkdir()
    env["HOME"], env["TMPDIR"], env["XDG_CACHE_HOME"] = (
        str(OUT / "home"), str(OUT / "tmp"), str(cache))
    (OUT / "preflight.json").write_text(json.dumps(preflight, indent=2) + "\n")
    (OUT / "predecessor-receipts.json").write_text(json.dumps(original, indent=2) + "\n")
    result = {**preflight, "status": "HOLD", "pre_audit": "NOT_RUN",
              "post_audit": "NOT_RUN", "test_exit": None}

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
        code = stage(old_test, "loopback-bearer", 5400)
        result["test_exit"] = code
        actual = read_json(OUT / "loopback-bearer.json")
        result["actual_test_exit"] = actual["exit"]
        output = (OUT / "loopback-bearer.stdout").read_text(errors="replace") + "\n" + \
                 (OUT / "loopback-bearer.stderr").read_text(errors="replace")
        result["classification"] = classifier.classify(output)
        if code not in (75, 124, 130) and not r._cancelled and min(
                r.free(Path("/")), r.free(SDK), r.free(OUT)) >= r.GUARD:
            if stage(graph, "graph-after", 300) == 0:
                result["post_audit"] = r.audit(SDK, scratch, OUT / "graph-after.stdout", env)
        if (code == 0 and not r._cancelled and result["classification"]["clean"]
                and result["pre_audit"] == result["post_audit"] == AUDIT):
            verified_receipt(r, OUT, "loopback-bearer", old_test, 0)
            verified_receipt(r, OUT, "graph-before", graph, 0)
            verified_receipt(r, OUT, "graph-after", graph, 0)
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return code if code > 0 else 1
    finally:
        result["prior_receipts_unchanged"] = inventory(r, PRIOR) == original
        if not result["prior_receipts_unchanged"]:
            result["status"] = "INTEGRITY_FAIL"
        (OUT / "summary.json").write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, indent=2))
        require(result["prior_receipts_unchanged"], "prior top-level receipts changed")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        print("HOLD:", type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
