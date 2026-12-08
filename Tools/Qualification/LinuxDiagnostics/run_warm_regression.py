#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bounded regression of the exact, already-built LNX01 GREEN candidate.

Use the same detached checkout and run-002 scratch/cache exclusively.
Never re-resolve, switch the checkout, or delete historical receipts.
"""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
SDK = Path("/workspaces/rc1-diagnostic-source")
ROOT = Path("/workspaces")
CACHE = ROOT / "rc1-linux-run-002"
RED = ROOT / "rc1-linux-run-003-signal"
GREEN = ROOT / "rc1-linux-run-004-green"
OUT = ROOT / "rc1-linux-run-005-regression"
CANDIDATE = "a64f5a093b7cb71b02c1566f5047bb0590121e5e"
TREE = "9222669eb60887d72afa12275835325902b6e567"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
TESTS = (
    "nativeHTTPTaskStatusNotificationsUseOwnedListenStreams",
    "nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose",
    "boundReadinessClosesAcceptedSubscriptionChannelsAndListener",
    "tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen",
    "nativeTLSPeerProcessExitCancelsBeforeResponseHead",
)


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def blob(path):
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def read(path):
    return json.loads(path.read_text())


def inventory(r, directory):
    return {p.name: r.digest(p) for p in sorted(directory.iterdir()) if p.is_file()}


def main():
    require(sys.argv[1:] == ["--execute"], "explicit --execute required")
    require(blob(HERE / "rc1_diagnostic.py") == "ea792924b1c690c382795470fc9c9f7f7efdded3"
            and blob(HERE / "qualification_support.py") == "21ae112630b5e62d041b0c65a3f556742c32d3fb",
            "support source mismatch")
    import rc1_diagnostic as r
    r.SDK, r.TREE = CANDIDATE, TREE
    require(platform.system() == "Linux" and platform.machine() == "x86_64", "wrong platform")
    os_release = Path("/etc/os-release").read_text().splitlines()
    require("ID=ubuntu" in os_release and 'VERSION_ID="24.04"' in os_release, "wrong distribution")
    scratch, cache = CACHE / "scratch", CACHE / "cache"
    require(not OUT.exists() and all(p.resolve(strict=True) == p and p.is_dir()
            for p in (SDK, CACHE, RED, GREEN, scratch, cache)), "unexpected workspace paths")
    require(len({p.stat().st_dev for p in (SDK, scratch, cache, OUT.parent)}) == 1, "build volume mismatch")
    require(min(r.free(Path("/")), r.free(OUT.parent)) >= 16*r.GIB, "less than 16 GiB entry headroom")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"], "LANG": "C.UTF-8",
           "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    r.exact_source(SDK, env)
    detached = subprocess.run(["git", "-C", str(SDK), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "SDK checkout must remain detached")
    prior = read(GREEN / "summary.json")
    require(prior["status"] == "PASS_SCOPED_PENDING_REVIEW" and prior["sdk"] == CANDIDATE
            and prior["tree"] == TREE and prior["lock"] == r.LOCK
            and prior["pre_audit"] == prior["post_audit"] == AUDIT and prior["test_exit"] == 0
            and all(prior[k] is True for k in ("signal_reset_observed", "sigterm_exit_observed",
                    "stop_joined_observed", "named_test_pass_observed", "prior_receipts_unchanged")),
            "prior GREEN summary mismatch")
    swift = r.read("swift", "--version", env=env)
    curl = r.read("/usr/bin/curl", "--version", env=env).splitlines()[0]
    require(swift == prior["swift"] and "Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift
            and "Target: x86_64-unknown-linux-gnu" in swift and curl == prior["curl"], "toolchain drift")
    hashes = {str(d): inventory(r,d) for d in (CACHE, RED, GREEN)}
    require({str(d): hashes[str(d)] for d in (CACHE, RED)} == read(GREEN / "predecessor-receipts.json"),
            "prior RED receipts drift")
    for stage in ("checkout", "graph-before", "diagnostic", "graph-after"):
        rec = read(GREEN / (stage+".json"))
        require(rec["exit"] == 0 and rec["reason"] == "completed" and rec["cleanup"] == "JOINED",
                "prior GREEN stage failure")
        for stream in ("stdout", "stderr"):
            require(r.digest(GREEN / (stage+"."+stream)) == rec[stream+"_sha256"], "prior log drift")
    require(hashes[str(GREEN)]["diagnostic.stdout"] ==
            "e468b9eaffdcd75a30b740c2fb53054f0fe88cb56e3cad2926ae31f5f59db359"
            and hashes[str(GREEN)]["diagnostic.stderr"] ==
            "f4f9d09c9399b616034abdea73653a2fa2b751a176ffacf7e97b735d91fe355a",
            "reported GREEN log digest mismatch")
    require(r.audit(SDK, scratch, GREEN / "graph-after.stdout", env) == AUDIT, "cached graph mismatch")
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for name in ("home", "tmp"):
        (OUT / name).mkdir()
    env["HOME"], env["TMPDIR"] = str(OUT/"home"), str(OUT/"tmp")
    env["XDG_CACHE_HOME"] = str(cache)
    (OUT/"predecessor-receipts.json").write_text(json.dumps(hashes, indent=2)+"\n")
    result = {"status": "HOLD", "sdk": CANDIDATE, "tree": TREE, "lock": r.LOCK,
              "swift": swift, "curl": curl, "configuration": "debug", "network_isolated": False,
              "scratch_reused_from": "run-002", "pre_audit": "NOT_RUN", "post_audit": "NOT_RUN",
              "tests": {name: {"status": "NOT_RUN"} for name in TESTS}}
    common = ["--package-path", str(SDK), "--scratch-path", str(scratch),
              "--cache-path", str(cache), "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]

    def stage(command, name, seconds):
        return r.run_owned(command, name, seconds, SDK, OUT, env)

    try:
        if stage(graph, "graph-before", 300):
            return 1
        result["pre_audit"] = r.audit(SDK, scratch, OUT/"graph-before.stdout", env)
        for i, name in enumerate(TESTS, 1):
            if r._cancelled or min(r.free(Path("/")), r.free(OUT.parent)) < r.GUARD:
                break
            label = f"{i:02d}-{name}"
            row = result["tests"][name]
            row["status"] = "STARTED"
            rc = stage(["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c", "debug",
                        "--filter", name], label, 900)
            rec = read(OUT/(label+".json"))
            output = (OUT/(label+".stdout")).read_text(errors="replace")
            passed = bool(re.search(r"\bTest\s+" + re.escape(name) + r"\([^)]*\)\s+passed\b", output))
            failed = bool(re.search(r"\bTest\s+" + re.escape(name) + r"\([^)]*\)\s+failed\b", output))
            parameter_receipts = True
            if name == "boundReadinessClosesAcceptedSubscriptionChannelsAndListener":
                parameter_receipts = all(any(line.startswith("LIFECYCLE_PHASE tls="+tls+" ")
                    and "service.and.client.joined" in line for line in output.splitlines())
                    for tls in ("false","true"))
            row.update(exit=rc, actual_exit=rec["exit"], reason=rec["reason"], cleanup=rec["cleanup"],
                       named_pass=passed, named_fail=failed, parameter_join_receipts=parameter_receipts)
            if rc == 0 and passed and parameter_receipts and rec["reason"] == "completed" and rec["cleanup"] == "JOINED":
                row["status"] = "PASS_SCOPED_PENDING_REVIEW"
            elif rc != 0 and failed and rec["reason"] == "completed" and rec["cleanup"] == "JOINED":
                row["status"] = "RUNTIME_RED"
            else:
                row["status"] = "HOLD"
            print(name, row["status"], flush=True)
            if rec["reason"] != "completed" or rec["cleanup"] != "JOINED":
                break
        if not r._cancelled and min(r.free(Path("/")), r.free(OUT.parent)) >= r.GUARD:
            if stage(graph, "graph-after", 300) == 0:
                result["post_audit"] = r.audit(SDK, scratch, OUT/"graph-after.stdout", env)
        if result["pre_audit"] == result["post_audit"] == AUDIT and all(
                row["status"] == "PASS_SCOPED_PENDING_REVIEW" for row in result["tests"].values()) and not r._cancelled:
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return 1
    finally:
        result["prior_receipts_unchanged"] = hashes == {str(d): inventory(r,d) for d in (CACHE, RED, GREEN)}
        if not result["prior_receipts_unchanged"]:
            result["status"] = "INTEGRITY_FAIL"
        (OUT/"summary.json").write_text(json.dumps(result, indent=2)+"\n")
        print(json.dumps(result, indent=2))
        require(result["prior_receipts_unchanged"], "prior receipt inventory changed")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        print("HOLD:", type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
