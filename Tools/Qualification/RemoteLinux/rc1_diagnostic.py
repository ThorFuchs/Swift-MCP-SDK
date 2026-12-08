#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Explicit, local-only execution of the first RC1 Linux diagnostic.

No CI trigger, provisioning, push, upload, or secret forwarding. Run on a reviewed
Ubuntu 24.04 environment with the official Swift 6.4.2 toolchain installed.
Preflight is read-only. --execute creates only the designated new run directory.
Raw receipts stay in that directory and require review before any publication.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
from qualification_support import enable_subreaper, execute_owned, workspace_checkouts

SDK = "b4c8c29dcc6e45a0c5964a1a95205f65a7f0aa1e"
TREE = "e0ec1ceaaa35c5d5c51924c62be00524aa19844e"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
TEST = "nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals"
GIB = 1024 ** 3
GUARD = 4 * GIB
_cancelled = False


def note_signal(_number, _frame):
    global _cancelled
    _cancelled = True


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def read(*command, env):
    return subprocess.check_output(command, text=True, env=env, timeout=30).strip()


def git(path, *args, env):
    return read("git", "-c", "core.fsmonitor=false", "-C", str(path), *args, env=env)


def exact_source(sdk, env):
    require(git(sdk, "rev-parse", "HEAD", env=env) == SDK, "SDK commit mismatch")
    require(git(sdk, "rev-parse", "HEAD^{tree}", env=env) == TREE, "SDK tree mismatch")
    require(digest(sdk / "Package.resolved") == LOCK, "root lock mismatch")
    require(not git(sdk, "status", "--porcelain", "--untracked-files=all", env=env),
            "SDK checkout is not clean")


def pins(sdk):
    lock = json.loads((sdk / "Package.resolved").read_text())
    result = {p["identity"]: p for p in lock["pins"]}
    require(lock["version"] == 3 and len(lock["pins"]) == len(result) == 27,
            "unexpected lock inventory")
    return result


def normalized(url):
    return url.rstrip("/").removesuffix(".git").casefold()


def audit(sdk, scratch, graph_file, env):
    exact_source(sdk, env)
    expected = pins(sdk)
    graph = json.loads(graph_file.read_text())
    observed = {}
    pending = list(graph["dependencies"])
    while pending:
        node = pending.pop()
        identity = node["identity"]
        location = node["url"]
        version = node["version"]
        value = (normalized(location), version)
        require(identity not in observed or observed[identity] == value,
                "inconsistent dependency graph identity")
        observed[identity] = value
        pending.extend(node["dependencies"])
    require(set(observed) == set(expected), "resolved graph identity set mismatch")
    state = json.loads((scratch / "workspace-state.json").read_text())
    checkouts = workspace_checkouts(expected, state, scratch / "checkouts")
    for identity, pin in expected.items():
        require(observed[identity] == (normalized(pin["location"]), pin["state"]["version"]),
                "dependency source/version mismatch: " + identity)
        checkout = checkouts[identity]
        require(git(checkout, "rev-parse", "HEAD", env=env) == pin["state"]["revision"],
                "checkout revision mismatch: " + identity)
        require(not git(checkout, "status", "--porcelain", "--untracked-files=all", env=env),
                "dirty dependency checkout: " + identity)
    return "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"


def free(path):
    return shutil.disk_usage(path).free


def run_owned(command, name, limit, sdk, out, env):
    """Write separate receipts for actual exit, guard and descendant cleanup."""
    log = out / (name + ".stdout")
    err = out / (name + ".stderr")
    with log.open("wb") as stdout, err.open("wb") as stderr:
        receipt = execute_owned(command, env=env, stdout=stdout, stderr=stderr,
                                free_bytes=lambda: min(free(Path("/")), free(sdk), free(out)),
                                minimum=GUARD, timeout=limit,
                                cancelled=lambda: _cancelled)
    receipt.update({"stage": name, "command": command,
                    "stdout_sha256": digest(log), "stderr_sha256": digest(err)})
    (out / (name + ".json")).write_text(json.dumps(receipt, indent=2) + "\n")
    print(name, "exit", receipt["exit"], "reason", receipt["reason"],
          "cleanup", receipt["cleanup"])
    require(receipt["cleanup"] != "NOT_JOINED", "owned subprocesses did not join")
    if receipt["reason"] != "completed":
        return {"disk_guard": 75, "timeout": 124, "interrupted": 130}.get(receipt["reason"], 1)
    require(receipt["cleanup"] == "JOINED" and receipt["exit"] is not None,
            "missing completed process receipt")
    return receipt["exit"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", required=True, type=Path)
    parser.add_argument("--run-dir", required=True, type=Path)
    parser.add_argument("--arch", required=True, choices=["aarch64", "x86_64"])
    parser.add_argument("--entry-free-gib", type=int, choices=[10, 16], default=16,
                        help="Initial build-volume headroom; 10 is the separate hosted proposal floor")
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    sdk = args.sdk.resolve(strict=True)
    out = args.run_dir.resolve()
    require(out.parent.is_dir() and not out.exists(), "run directory must be new")
    require(sdk != out and sdk not in out.parents, "run directory must be outside SDK")
    require(platform.system() == "Linux" and platform.machine() == args.arch,
            "unexpected Linux guest architecture")
    distro = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines()
                  if "=" in line and not line.startswith("#"))
    require(distro.get("ID", "").strip('"') == "ubuntu"
            and distro.get("VERSION_ID", "").strip('"') == "24.04",
            "Ubuntu 24.04 required")
    # Explicit environment allowlist. No GitHub token, agent, or proxy forwarding.
    env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8",
           "HOME": os.environ["HOME"], "GIT_TERMINAL_PROMPT": "0",
           "GIT_OPTIONAL_LOCKS": "0", "GIT_CONFIG_GLOBAL": "/dev/null",
           "GIT_CONFIG_NOSYSTEM": "1"}
    exact_source(sdk, env)
    pins(sdk)
    swift = read("swift", "--version", env=env)
    require(re.search(r"\bSwift version 6\.4\.2\b", swift), "exact Swift 6.4.2 required")
    require(args.arch + "-unknown-linux-gnu" in swift, "Swift compiler target mismatch")
    curl = read("/usr/bin/curl", "--version", env=env).splitlines()[0]
    require(min(free(Path("/")), free(sdk), free(out.parent)) >= GUARD,
            "initial 4 GiB guard")
    # Conservative entry gate for a fresh root checkout and build. Not a capacity proof.
    require(free(out.parent) >= args.entry_free_gib * GIB,
            "insufficient initial build-volume headroom")
    preflight = {"status": "READY_TO_ATTEMPT_NOT_QUALIFIED",
                 "sdk": SDK, "tree": TREE, "lock": LOCK, "arch": args.arch,
                 "swift": swift, "curl": curl, "build_free_bytes": free(out.parent),
                 "root_free_bytes": free(Path("/")),
                 "entry_free_gib": args.entry_free_gib,
                 "network_isolated": False,
                 "note": "Verify official toolchain provenance and native host architecture independently."}
    print(json.dumps(preflight, indent=2))
    if not args.execute:
        return 0
    enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for name in ("home", "tmp", "cache", "scratch"):
        (out / name).mkdir()
    env["HOME"] = str(out / "home")
    env["TMPDIR"] = str(out / "tmp")
    env["XDG_CACHE_HOME"] = str(out / "cache")
    (out / "preflight.json").write_text(json.dumps(preflight, indent=2) + "\n")
    scratch = out / "scratch"
    common = ["--package-path", str(sdk), "--scratch-path", str(scratch),
              "--cache-path", str(out / "cache")]
    package = ["swift", "package", *common]
    result = {"status": "HOLD", "pre_audit": "NOT_RUN", "post_audit": "NOT_RUN",
              "test_exit": None, "named_test_pass_observed": False}
    try:
        if run_owned(package + ["--force-resolved-versions", "resolve"],
                     "resolve", 1200, sdk, out, env):
            return 1
        graph_cmd = package + ["--disable-automatic-resolution", "show-dependencies", "--format", "json"]
        if run_owned(graph_cmd, "graph-before", 300, sdk, out, env):
            return 1
        result["pre_audit"] = audit(sdk, scratch, out / "graph-before.stdout", env)
        status = run_owned(["swift", "test", *common, "--disable-automatic-resolution",
                            "--jobs", "2", "--no-parallel", "-c", "debug", "--filter", TEST],
                           "diagnostic", 5400, sdk, out, env)
        result["test_exit"] = status
        log = (out / "diagnostic.stdout").read_text(errors="replace") + \
              (out / "diagnostic.stderr").read_text(errors="replace")
        result["named_test_pass_observed"] = bool(re.search(
            r"\bTest\s+" + TEST + r"\(\)\s+passed\b", log))
        if status not in (75, 124, 130) and not _cancelled and min(free(Path("/")), free(sdk), free(out)) >= GUARD:
            if run_owned(graph_cmd, "graph-after", 300, sdk, out, env) == 0:
                result["post_audit"] = audit(sdk, scratch, out / "graph-after.stdout", env)
        if (status == 0 and not _cancelled and result["named_test_pass_observed"]
                and result["pre_audit"] == result["post_audit"]):
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return status if status > 0 else 1
    finally:
        (out / "summary.json").write_text(json.dumps(result, indent=2) + "\n")
        print(json.dumps(result, indent=2))
        print("Raw receipts remain local; review before sharing.")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        print("HOLD:", type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
