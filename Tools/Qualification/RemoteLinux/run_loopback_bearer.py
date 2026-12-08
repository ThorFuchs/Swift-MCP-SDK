#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fresh guarded native Loopback Protected consumer qualification, Issue #28.

Read-only preflight unless --execute. Exact source, no previous run mutation,
no hosted workflow, no credentials or private artifacts transferred.
Uses the reviewed historical Linux supervisor/auditor without changing its bytes.
"""
import argparse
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
SDK = "37f26dd362845051b5af10cb545ae3b6c9848830"
TREE = "a87668c574da4d12e75dc4f4b15f745377fec5cb"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
EXPECTED = {
    "rejectsNonLiteralLoopbackBind(_:)": 6,
    "bearerParserPreservesExistingSyntaxAndBound()": 1,
    "localBearerAuthenticationScopesRevocationAndPublicClient()": 1,
    "revocationEndsOnlyTheOwnedSubscription()": 1,
    "dualLoopbackListenersSharePortAndJoinIndependently()": 1,
}
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
DURATION = r"[0-9]+(?:\.[0-9]+)? seconds?"


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def blob(path):
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def classify(output):
    lines = output.splitlines()
    result = {}
    for name, count in EXPECTED.items():
        title = name + (f" with {count} test cases" if count > 1 else "")
        result[name] = sum(bool(re.fullmatch(
            r"✔ Test " + re.escape(title) + r" passed after " + DURATION + r"\.", line
        )) for line in lines) == 1
    aggregate = sum(bool(re.fullmatch(
        r"✔ Test run with 5 tests in 1 suite passed after " + DURATION + r"\.", line
    )) for line in lines) == 1
    started = sum(line == "◇ Test run started." for line in lines) == 1
    adverse = any(line.startswith(("✘ ", "↷ ")) or
                  re.search(r"\b(?:known issues?|was cancelled|skipped)\b", line)
                  for line in lines if line.startswith(("✔ ", "✘ ", "↷ ", "◇ ")))
    return {"named_pass": result, "aggregate": aggregate, "one_run": started,
            "adverse_test_outcome": adverse,
            "clean": all(result.values()) and aggregate and started and not adverse}


def self_test():
    valid = "\n".join(["◇ Test run started."] + [
        "✔ Test " + name + (f" with {count} test cases" if count > 1 else "") +
        " passed after 1.234 seconds." for name, count in EXPECTED.items()
    ] + ["✔ Test run with 5 tests in 1 suite passed after 2 seconds."])
    require(classify(valid)["clean"], "positive classifier control")
    for bad in (valid.replace("6 test cases", "5 test cases"),
                valid.replace("5 tests in 1 suite", "4 tests in 1 suite"),
                valid.replace("✔ Test revocation", "✘ Test revocation"),
                valid + "\n↷ Test other() skipped.",
                valid + "\n◇ Test run started."):
        require(not classify(bad)["clean"], "negative classifier control")
    print("PASS_SYNTHETIC_CLASSIFIER_ONLY: 6 controls")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--sdk", type=Path)
    parser.add_argument("--run-dir", type=Path)
    parser.add_argument("--arch", choices=["x86_64", "aarch64"])
    parser.add_argument("--configuration", choices=["debug", "release"], default="debug")
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        require(not args.execute and args.sdk is None and args.run_dir is None, "self-test is isolated")
        self_test()
        return 0
    require(args.sdk is not None and args.run_dir is not None and args.arch is not None, "missing execution arguments")
    require(blob(HERE / "rc1_diagnostic.py") == "ea792924b1c690c382795470fc9c9f7f7efdded3", "launcher blob mismatch")
    require(blob(HERE / "qualification_support.py") == "21ae112630b5e62d041b0c65a3f556742c32d3fb", "support blob mismatch")
    import rc1_diagnostic as r
    # Bind the original exact-source audit to the new immutable candidate in
    # this dedicated process. Do not invoke historical r.main() or change its file.
    r.SDK, r.TREE, r.LOCK = SDK, TREE, LOCK
    sdk = args.sdk.resolve(strict=True)
    out = args.run_dir.resolve()
    require(out.parent.is_dir() and not out.exists(), "run directory must be new")
    require(sdk != out and sdk not in out.parents and out not in sdk.parents, "run directory must be separate")
    require(platform.system() == "Linux" and platform.machine() == args.arch, "unexpected native Linux architecture")
    distro = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines()
                  if "=" in line and not line.startswith("#"))
    require(distro.get("ID", "").strip('"') == "ubuntu" and distro.get("VERSION_ID", "").strip('"') == "24.04", "Ubuntu 24.04 required")
    env = {"PATH": os.environ["PATH"], "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8",
           "HOME": os.environ["HOME"], "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    r.exact_source(sdk, env)
    r.pins(sdk)
    swift = r.read("swift", "--version", env=env)
    require(re.search(r"\bSwift version 6\.4\.2\b", swift) and args.arch + "-unknown-linux-gnu" in swift, "exact toolchain/target required")
    require(min(r.free(Path("/")), r.free(sdk), r.free(out.parent)) >= r.GUARD, "initial 4 GiB guard")
    require(r.free(out.parent) >= 16 * r.GIB, "16 GiB fresh-build entry guard")
    receipt = {"status": "READY_TO_ATTEMPT_NOT_QUALIFIED", "sdk": SDK, "tree": TREE,
               "lock": LOCK, "arch": args.arch, "swift": swift,
               "configuration": args.configuration, "network_isolated": False,
               "build_free_bytes": r.free(out.parent)}
    print(json.dumps(receipt, indent=2))
    if not args.execute:
        return 0
    self_test()
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for name in ("home", "tmp", "cache", "scratch"):
        (out / name).mkdir()
    env["HOME"], env["TMPDIR"], env["XDG_CACHE_HOME"] = (str(out / "home"), str(out / "tmp"), str(out / "cache"))
    (out / "preflight.json").write_text(json.dumps(receipt, indent=2) + "\n")
    scratch = out / "scratch"
    common = ["--package-path", str(sdk), "--scratch-path", str(scratch), "--cache-path", str(out / "cache")]
    package = ["swift", "package", *common]
    result = {**receipt, "status": "HOLD", "pre_audit": "NOT_RUN", "post_audit": "NOT_RUN", "test_exit": None}
    try:
        if r.run_owned(package + ["--force-resolved-versions", "resolve"], "resolve", 1200, sdk, out, env):
            return 1
        graph = package + ["--disable-automatic-resolution", "show-dependencies", "--format", "json"]
        if r.run_owned(graph, "graph-before", 300, sdk, out, env):
            return 1
        result["pre_audit"] = r.audit(sdk, scratch, out / "graph-before.stdout", env)
        command = ["swift", "test", *common, "--disable-automatic-resolution", "--jobs", "2",
                   "--no-parallel", "-c", args.configuration, "--filter", "LoopbackProtectedCases"]
        code = r.run_owned(command, "loopback-bearer", 5400, sdk, out, env)
        result["test_exit"] = code
        output = (out / "loopback-bearer.stdout").read_text(errors="replace") + "\n" + (out / "loopback-bearer.stderr").read_text(errors="replace")
        result["classification"] = classify(output)
        if code not in (75, 124, 130) and not r._cancelled and min(r.free(Path("/")), r.free(sdk), r.free(out)) >= r.GUARD:
            if r.run_owned(graph, "graph-after", 300, sdk, out, env) == 0:
                result["post_audit"] = r.audit(sdk, scratch, out / "graph-after.stdout", env)
        if (code == 0 and not r._cancelled and result["classification"]["clean"]
                and result["pre_audit"] == result["post_audit"] == AUDIT):
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return code if code > 0 else 1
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
