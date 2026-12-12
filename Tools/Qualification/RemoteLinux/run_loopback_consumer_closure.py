#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact test-only loopback consumer closure; native Linux, explicit execution.

Read-only preflight, then reuse the existing detached SDK and scratch/cache
exclusively. Never resolve dependencies, erase evidence, dispatch CI or upload.
Release has a separate receipt directory and requires the new Debug GREEN.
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
OLD = "20cecb85a0d8e3112e2176a92f8cfaa2366e6eab"
OLD_TREE = "0cdbe7493b7109a34b74b1620e8fe587ccc16301"
SDK = "afffa4d49336f72a2742b522d6ef98f88b662010"
TREE = "cca4fc56560018d76cad067bfe522b85c10afa61"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
ROOT = Path("/workspaces")
SOURCE = ROOT / "rc1-loopback-feature-001-source"
RED = ROOT / "rc1-loopback-feature-001-debug"
GREEN = ROOT / "rc1-loopback-feature-002-debug"
REGRESSION = ROOT / "rc1-loopback-feature-003-regression-debug"
DEBUG = ROOT / "rc1-loopback-consumer-004-debug"
RELEASE = ROOT / "rc1-loopback-consumer-005-release"
DELTA = {"Tests/MCPHTTPClientTests/LoopbackProtectedTests.swift",
         "Docs/Release/Proposals/LOOPBACK-BEARER-QUALIFICATION.md"}
HELPERS = {
    "rc1_diagnostic.py": "ea792924b1c690c382795470fc9c9f7f7efdded3",
    "qualification_support.py": "21ae112630b5e62d041b0c65a3f556742c32d3fb",
    "run_loopback_bearer.py": "57a98194622108e94c50ca6fad4e0f5252e1ba80",
    "run_loopback_bearer_warm.py": "32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a",
    "reconcile_loopback_regression.py": "8e0da73d3e3bb3a8fc2a581f83e8efbcb6f730cd",
}
NEW = {
    "supplementalAuthorizationRequiresExplicitPermissionAndCatalogScope()": 1,
    "developmentModeRefusesCredentialsBeforeProviderEffects()": 1,
    "pinnedLocalClientDoesNotFollowRedirectOrForwardBearer()": 1,
}
START = "◇ Test run started."
DURATION = r"[0-9]+(?:\.[0-9]+)? seconds?"
END = re.compile(r"✔ Test run with (\d+) tests in (\d+) suites? passed after " + DURATION + r"\.")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify_helpers():
    for name, expected in HELPERS.items():
        data = (HERE / name).read_bytes()
        actual = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        require(actual == expected, "helper blob mismatch: " + name)


def groups(feature, regression):
    result = {}
    for name, suites, tests in regression.GROUPS:
        if name == "MCPHTTPClientTests":
            tests = {**tests, **feature.EXPECTED, **NEW}
            suites = 3
        result[name] = (suites, tests)
    require(sum(len(tests) for _, tests in result.values()) == 26 and
            sum(sum(tests.values()) for _, tests in result.values()) == 38,
            "test population drift")
    return result


def event(line):
    return line.startswith(("◇ ", "✔ ", "✘ ", "↷ "))


def classify(stdout, stderr, expected):
    require(not any(event(line) for line in stderr.splitlines()),
            "unexpected Swift Testing events on stderr")
    all_tests = {name: count for _, tests in expected.values() for name, count in tests.items()}
    active, results = None, {}
    for line in stdout.splitlines():
        if event(line):
            require(not line.startswith(("✘ ", "↷ ")) and not re.search(
                r"\b(?:known issues?|was cancelled|skipped)\b", line), "adverse test outcome")
        if line == START:
            require(active is None and len(results) < len(expected), "unexpected start")
            active = {}
        elif line.startswith("✔ Test run"):
            match = END.fullmatch(line)
            require(active is not None and match is not None, "invalid aggregate")
            hits = [target for target, (suites, tests) in expected.items()
                    if set(active) == set(tests) and
                    (int(match[1]), int(match[2])) == (len(tests), suites)]
            require(len(hits) == 1 and hits[0] not in results, "wrong or duplicate runner membership")
            target = hits[0]
            tests = expected[target][1]
            results[target] = {"functions": len(tests), "cases": sum(tests.values()),
                               "aggregate": line, "named_pass_lines": active}
            active = None
        elif line.startswith("✔ Test "):
            require(active is not None, "test result outside run")
            hits = [name for name, count in all_tests.items() if re.fullmatch(
                r"✔ Test " + re.escape(name + (f" with {count} test cases" if count > 1 else ""))
                + r" passed after " + DURATION + r"\.", line)]
            require(len(hits) == 1 and hits[0] not in active, "unexpected or repeated named pass")
            active[hits[0]] = line
        elif event(line):
            require(active is not None and not line.startswith("◇ Test run"), "unknown boundary")
    require(active is None and set(results) == set(expected), "missing or extra run")
    return {"runs": results, "functions": sum(x["functions"] for x in results.values()),
            "cases": sum(x["cases"] for x in results.values())}


def self_test(expected):
    pieces = []
    for _, (suites, tests) in expected.items():
        pieces.append("\n".join([START] + [
            "✔ Test " + name + (f" with {count} test cases" if count > 1 else "") +
            " passed after 0.001 seconds." for name, count in tests.items()] +
            [f"✔ Test run with {len(tests)} tests in {suites} " +
             ("suite" if suites == 1 else "suites") + " passed after 1 second."]))
    good = "\n".join(pieces)
    require(classify(good, "", expected)["cases"] == 38, "positive fixture")
    require(classify("\n".join(reversed(pieces)), "", expected)["functions"] == 26,
            "reordered runner fixture")
    for bad, stderr in [
        (good.replace("6 test cases", "5 test cases"), ""),
        (good.replace("8 test cases", "7 test cases"), ""),
        (good.replace("12 tests in 3 suites", "12 tests in 2 suites"), ""),
        (good.replace("✔ Test nativeTLSVerified", "✘ Test nativeTLSVerified"), ""),
        (good + "\n" + START, ""),
        (good + "\n↷ Test other() skipped.", ""),
        (good.replace(START, "", 1), ""),
        (good + "\n" + pieces[0], ""),
        (good, START),
        (good.replace("nativeTLSValidatesTrustAndServesProtectedMetadata",
                      "aChallengeIsAnsweredAndTheRequestSentOnceMore", 1), ""),
    ]:
        try:
            classify(bad, stderr, expected)
        except ValueError:
            continue
        raise ValueError("negative classifier control accepted")
    print("PASS_SYNTHETIC_CONSUMER_CLASSIFIER_ONLY: 12 controls")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--configuration", choices=("debug", "release"), default="debug")
    parser.add_argument("--entry-free-gib", type=int, choices=(12, 16), default=16)
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    require(not (args.self_test and args.execute), "self-test is isolated")
    require(args.configuration == "debug" or args.entry_free_gib == 16,
            "12 GiB is an explicit test-only warm Debug option, not Release")
    verify_helpers()
    import rc1_diagnostic as r
    import run_loopback_bearer as feature
    import run_loopback_bearer_warm as previous
    import reconcile_loopback_regression as regression
    expected = groups(feature, regression)
    self_test(expected)
    if args.self_test:
        return 0
    require(platform.system() == "Linux" and platform.machine() == "x86_64", "wrong architecture")
    distro = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines()
                  if "=" in line and not line.startswith("#"))
    require(distro.get("ID", "").strip('"') == "ubuntu" and
            distro.get("VERSION_ID", "").strip('"') == "24.04", "Ubuntu 24.04 required")
    scratch, cache = RED / "scratch", RED / "cache"
    out = DEBUG if args.configuration == "debug" else RELEASE
    prior_dirs = [RED, GREEN, REGRESSION] + ([DEBUG] if args.configuration == "release" else [])
    require(all(p.resolve(strict=True) == p and p.is_dir()
                for p in (ROOT, SOURCE, scratch, cache, *prior_dirs)), "unexpected path")
    require(not out.exists() and not out.is_symlink(), "new receipt directory required")
    require(len({p.stat().st_dev for p in (ROOT, SOURCE, scratch, cache)}) == 1, "build-volume mismatch")
    require(r.GIB == 1024**3 and r.GUARD == 4*r.GIB, "live disk guard changed")
    def capacity():
        return {str(p): r.free(p) for p in (Path("/"), SOURCE, ROOT)}
    free = capacity()
    print(json.dumps({"phase":"capacity-preflight","free_bytes_by_path":free,
                      "entry_free_gib":args.entry_free_gib,"live_guard_bytes":r.GUARD}, indent=2))
    require(min(free.values()) >= args.entry_free_gib*r.GIB, "entry headroom HOLD")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"], "LANG": "C.UTF-8",
           "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    swift = r.read("swift", "--version", env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "toolchain mismatch")
    r.SDK, r.TREE, r.LOCK = (OLD, OLD_TREE, LOCK) if args.configuration == "debug" else (SDK, TREE, LOCK)
    r.exact_source(SOURCE, env)
    detached = subprocess.run(["git", "-C", str(SOURCE), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "source must be detached")
    require(r.git(SOURCE, "rev-parse", SDK+"^{tree}", env=env) == TREE, "successor tree mismatch")
    require(r.git(SOURCE, "merge-base", OLD, SDK, env=env) == OLD, "successor ancestry mismatch")
    require(set(r.git(SOURCE, "diff", "--name-only", OLD, SDK, env=env).splitlines()) == DELTA,
            "unexpected source delta")
    original = {d.name: previous.inventory(r, d) for d in prior_dirs}
    historical = regression.reconcile(REGRESSION)
    require(historical["status"] == "PASS_SCOPED_PENDING_REVIEW" and
            historical["test_functions_passed"] == 18 and historical["test_cases"] == 25,
            "prior reconciliation mismatch")
    require(r.audit(SOURCE, scratch, REGRESSION / "graph-after.stdout", env) == AUDIT,
            "cached graph mismatch")
    common = ["--package-path", str(SOURCE), "--scratch-path", str(scratch),
              "--cache-path", str(cache), "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]
    pattern = "|".join(re.escape(name.split("(")[0]) for _, tests in expected.values() for name in tests)
    def command(configuration):
        return ["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c",
                configuration, "--filter", pattern]
    if args.configuration == "release":
        d = previous.read_json(DEBUG / "summary.json")
        require(d["status"] == "PASS_SCOPED_PENDING_REVIEW" and d["sdk"] == SDK and
                d["tree"] == TREE and d["lock"] == LOCK and d["swift"] == swift and
                d["configuration"] == "debug" and d["test_exit"] == d["actual_test_exit"] == 0 and
                d["pre_audit"] == d["post_audit"] == AUDIT and d["prior_receipts_unchanged"] is True,
                "same-candidate Debug prerequisite missing")
        require(previous.read_json(DEBUG / "predecessor-receipts.json") ==
                {k:v for k,v in original.items() if k != DEBUG.name}, "Debug predecessor drift")
        for stage, cmd in (("graph-before", graph), ("consumer-closure", command("debug")), ("graph-after", graph)):
            previous.verified_receipt(r, DEBUG, stage, cmd, 0)
        checked = classify((DEBUG / "consumer-closure.stdout").read_text(encoding="utf-8"),
                           (DEBUG / "consumer-closure.stderr").read_text(encoding="utf-8"), expected)
        require(checked == d["classification"], "Debug classifier mismatch")
    require({d.name: previous.inventory(r, d) for d in prior_dirs} == original,
            "preflight receipt drift")
    receipt = {"status":"READY_TO_ATTEMPT_NOT_QUALIFIED","sdk":SDK,"tree":TREE,"lock":LOCK,
               "swift":swift,"arch":"x86_64","configuration":args.configuration,
               "entry_free_gib":args.entry_free_gib,"live_guard_bytes":r.GUARD,
               "capacity_preflight":free,"network_isolated":False,
               "expected_functions":26,"expected_cases":38,"historical_regression_reconciled":True}
    print(json.dumps(receipt, indent=2))
    if not args.execute:
        return 0
    free = capacity()
    require(min(free.values()) >= args.entry_free_gib*r.GIB, "entry headroom before execution HOLD")
    receipt["capacity_before_execute"] = free
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for name in ("home", "tmp"):
        (out/name).mkdir()
    env["HOME"],env["TMPDIR"],env["XDG_CACHE_HOME"] = str(out/"home"),str(out/"tmp"),str(cache)
    (out/"preflight.json").write_text(json.dumps(receipt,indent=2)+"\n")
    (out/"predecessor-receipts.json").write_text(json.dumps(original,indent=2)+"\n")
    result = {**receipt,"status":"HOLD","pre_audit":"NOT_RUN","post_audit":"NOT_RUN","test_exit":None}
    def stage(cmd, name, seconds):
        return r.run_owned(cmd,name,seconds,SOURCE,out,env)
    try:
        if args.configuration == "debug":
            if stage(["git","-c","core.hooksPath=/dev/null","-C",str(SOURCE),
                      "switch","--detach",SDK],"checkout",60):
                return 1
        r.SDK,r.TREE,r.LOCK = SDK,TREE,LOCK
        r.exact_source(SOURCE,env)
        if stage(graph,"graph-before",300):
            return 1
        result["pre_audit"] = r.audit(SOURCE,scratch,out/"graph-before.stdout",env)
        cmd = command(args.configuration)
        code = stage(cmd,"consumer-closure",5400)
        result["test_exit"] = code
        result["actual_test_exit"] = previous.read_json(out/"consumer-closure.json")["exit"]
        try:
            result["classification"] = classify((out/"consumer-closure.stdout").read_text(encoding="utf-8"),
                                                (out/"consumer-closure.stderr").read_text(encoding="utf-8"),expected)
        except ValueError as exc:
            result["classification_error"] = str(exc)
        if code not in (75,124,130) and not r._cancelled and min(capacity().values()) >= r.GUARD:
            if stage(graph,"graph-after",300) == 0:
                result["post_audit"] = r.audit(SOURCE,scratch,out/"graph-after.stdout",env)
        if code == 0 and not r._cancelled and "classification" in result and \
                result["pre_audit"] == result["post_audit"] == AUDIT:
            for name, args_ in (("graph-before",graph),("consumer-closure",cmd),("graph-after",graph)):
                previous.verified_receipt(r,out,name,args_,0)
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return code if code > 0 else 1
    finally:
        result["prior_receipts_unchanged"] = {d.name:previous.inventory(r,d) for d in prior_dirs} == original
        if not result["prior_receipts_unchanged"]:
            result["status"] = "INTEGRITY_FAIL"
        (out/"summary.json").write_text(json.dumps(result,indent=2)+"\n")
        print(json.dumps(result,indent=2))
        require(result["prior_receipts_unchanged"],"prior top-level receipt drift")


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError, KeyError, TypeError) as exc:
        print("HOLD:", type(exc).__name__, str(exc), file=sys.stderr)
        sys.exit(1)
