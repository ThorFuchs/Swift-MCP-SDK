#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Focused native regression on the immutable Run 002 feature candidate.

Preflight is read-only. --execute requires exclusive use of the existing
detached source and scratch/cache, with a new receipt directory.
No checkout switch, new resolution, hosted job, upload or cleanup.
Default entry floor remains 16 GiB. Operator may explicitly select 12 GiB
for this exact warm-only attempt; the 4 GiB live guard is unchanged.
"""
import argparse
import json
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
SDK = "20cecb85a0d8e3112e2176a92f8cfaa2366e6eab"
TREE = "0cdbe7493b7109a34b74b1620e8fe587ccc16301"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
ROOT = Path("/workspaces")
SOURCE = ROOT / "rc1-loopback-feature-001-source"
RED = ROOT / "rc1-loopback-feature-001-debug"
GREEN = ROOT / "rc1-loopback-feature-002-debug"
OUT = ROOT / "rc1-loopback-feature-003-regression-debug"

# Exact existing test declarations inspected on SDK, no broad suite wildcard.
EXPECTED = {
    "malformedBearerRequestReturns400BeforeVerifier(_:)": 8,
    "duplicateCredentialsNeverSelectAWinningToken()": 1,
    "missingAndUnsupportedCredentialsGetAnUnadorned401Challenge()": 1,
    "invalidVerifiedTokenRemains401AndScopeDenialRemains403()": 1,
    "authorizationByteCeilingIsCheckedBeforeVerification()": 1,
    "policyDoesNotConvertVerifierCancellationIntoAnHTTPDenial()": 1,
    "nativeTLSValidatesTrustAndServesProtectedMetadata()": 1,
    "nativeTLSAuthorizationChallengesScopesAndCredentialRedaction()": 1,
    "nativeTLSCatalogScopeChallengePrecedesProviderEffects()": 1,
    "nativeTLSVerifiedPrincipalOverridesClientInfoAcrossRequests()": 1,
    "nativeHTTPListenerJSONAndModernMethodFailures()": 1,
    "nativeHTTPHostOriginAndProxySpoofing()": 1,
    "nativeHTTPConfigurationRejectsAccidentalExposureAndDuplicateRun()": 1,
    "nativeHTTPDuplicateHostAndMirrorsHaveIndependentRejections()": 1,
    "aChallengeIsAnsweredAndTheRequestSentOnceMore()": 1,
    "aRequestIsRetriedAtMostOnce()": 1,
    "aStepUpMayFollowAFirstAuthorization()": 1,
    "noRetryWithoutNewCredentials()": 1,
}
DURATION = r"[0-9]+(?:\.[0-9]+)? seconds?"


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def classify(output):
    lines = output.splitlines()
    passes = {}
    for name, count in EXPECTED.items():
        title = name + (f" with {count} test cases" if count > 1 else "")
        matches = [line for line in lines if re.fullmatch(
            r"✔ Test " + re.escape(title) + r" passed after " + DURATION + r"\.", line)]
        passes[name] = matches[0] if len(matches) == 1 else None
    aggregate = sum(bool(re.fullmatch(
        r"✔ Test run with " + str(len(EXPECTED)) +
        r" tests(?: in [0-9]+ suites?)? passed after " + DURATION + r"\.", line
    )) for line in lines) == 1
    started = lines.count("◇ Test run started.") == 1
    adverse = any(line.startswith(("✘ ", "↷ ")) or
                  re.search(r"\b(?:known issues?|was cancelled|skipped)\b", line)
                  for line in lines if line.startswith(("✔ ", "✘ ", "↷ ", "◇ ")))
    return {"named_pass_lines": passes, "aggregate": aggregate, "one_run": started,
            "adverse_test_outcome": adverse,
            "clean": all(passes.values()) and aggregate and started and not adverse}


def self_test():
    sample = "\n".join(["◇ Test run started."] + [
        "✔ Test " + name + (f" with {count} test cases" if count > 1 else "") +
        " passed after 1.234 seconds." for name, count in EXPECTED.items()
    ] + [f"✔ Test run with {len(EXPECTED)} tests in 2 suites passed after 4 seconds."])
    require(classify(sample)["clean"], "positive classifier control")
    for bad in (sample.replace("8 test cases", "7 test cases"),
                sample.replace("18 tests", "17 tests"),
                sample.replace("✔ Test nativeTLSVerified", "✘ Test nativeTLSVerified"),
                sample + "\n↷ Test other() skipped.",
                sample + "\n◇ Test run started.",
                sample + "\n" + sample.splitlines()[1]):
        require(not classify(bad)["clean"], "negative classifier control")
    print("PASS_SYNTHETIC_REGRESSION_CLASSIFIER_ONLY: 7 controls")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--entry-free-gib", type=int, choices=(12, 16), default=16,
                        help="16 GiB default; explicit 12 GiB operator opt-in for this exact warm regression only")
    args = parser.parse_args()
    require(not (args.self_test and args.execute), "self-test is isolated")
    self_test()
    if args.self_test:
        return 0
    import hashlib
    for name, expected in {
        "rc1_diagnostic.py": "ea792924b1c690c382795470fc9c9f7f7efdded3",
        "qualification_support.py": "21ae112630b5e62d041b0c65a3f556742c32d3fb",
        "run_loopback_bearer.py": "57a98194622108e94c50ca6fad4e0f5252e1ba80",
        "run_loopback_bearer_warm.py": "32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a",
    }.items():
        data = (HERE / name).read_bytes()
        actual = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        require(actual == expected, "helper blob mismatch: " + name)
    import rc1_diagnostic as r
    import run_loopback_bearer as feature
    import run_loopback_bearer_warm as previous

    require(platform.system() == "Linux" and platform.machine() == "x86_64", "wrong architecture")
    distro = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines()
                  if "=" in line and not line.startswith("#"))
    require(distro.get("ID", "").strip('"') == "ubuntu" and
            distro.get("VERSION_ID", "").strip('"') == "24.04", "Ubuntu 24.04 required")
    scratch, cache = RED / "scratch", RED / "cache"
    require(all(p.resolve(strict=True) == p and p.is_dir()
                for p in (ROOT, SOURCE, RED, GREEN, scratch, cache)), "unexpected path")
    require(not OUT.exists() and not OUT.is_symlink(), "Run 003 must be new")
    require(len({p.stat().st_dev for p in (ROOT, SOURCE, scratch, cache)}) == 1, "build-volume mismatch")
    require(r.GIB == 1024 ** 3 and r.GUARD == 4 * r.GIB, "live disk guard changed")
    entry_floor = args.entry_free_gib * r.GIB

    def capacity():
        free = {str(path): r.free(path) for path in (Path("/"), SOURCE, ROOT)}
        return {"free_bytes_by_path": free, "minimum_free_bytes": min(free.values()),
                "entry_free_gib": args.entry_free_gib, "entry_floor_bytes": entry_floor,
                "live_guard_bytes": r.GUARD,
                "entry_policy": ("EXPLICIT_OPERATOR_WARM_ONLY_12_GIB"
                                 if args.entry_free_gib == 12 else "DEFAULT_16_GIB")}

    entry_capacity = capacity()
    print(json.dumps({"phase": "capacity-preflight", **entry_capacity}, indent=2))
    require(entry_capacity["minimum_free_bytes"] >= entry_floor,
            f"less than {args.entry_free_gib} GiB entry headroom")
    env = {"PATH": os.environ["PATH"], "HOME": os.environ["HOME"], "LANG": "C.UTF-8",
           "LC_ALL": "C.UTF-8", "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1"}
    swift = r.read("swift", "--version", env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "toolchain mismatch")
    r.SDK, r.TREE, r.LOCK = SDK, TREE, LOCK
    r.exact_source(SOURCE, env)
    detached = subprocess.run(["git", "-C", str(SOURCE), "symbolic-ref", "-q", "HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "source must be detached")
    original = {d.name: previous.inventory(r, d) for d in (RED, GREEN)}
    require(original[RED.name] == previous.read_json(GREEN / "predecessor-receipts.json"),
            "Run 001 receipt drift")
    require(original[RED.name]["summary.json"] ==
            "9226c0a52cc186ab0e660824104222ed11c009055c6fffcb0b8a4549ed9adbcc",
            "Run 001 summary hash mismatch")
    green = previous.read_json(GREEN / "summary.json")
    require(green["status"] == "PASS_SCOPED_PENDING_REVIEW" and green["sdk"] == SDK and
            green["tree"] == TREE and green["lock"] == LOCK and green["swift"] == swift and
            green["arch"] == "x86_64" and green["configuration"] == "debug" and
            green["network_isolated"] is False and green["test_exit"] == green["actual_test_exit"] == 0 and
            green["pre_audit"] == green["post_audit"] == AUDIT and
            green["prior_receipts_unchanged"] is True, "Run 002 summary mismatch")
    common = ["--package-path", str(SOURCE), "--scratch-path", str(scratch),
              "--cache-path", str(cache), "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]
    feature_test = ["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c",
                    "debug", "--filter", "LoopbackProtectedCases"]
    previous.verified_receipt(r, GREEN, "checkout",
        ["git", "-c", "core.hooksPath=/dev/null", "-C", str(SOURCE), "switch", "--detach", SDK], 0)
    previous.verified_receipt(r, GREEN, "graph-before", graph, 0)
    rec = previous.verified_receipt(r, GREEN, "loopback-bearer", feature_test, 0)
    previous.verified_receipt(r, GREEN, "graph-after", graph, 0)
    raw = (GREEN / "loopback-bearer.stdout").read_text(errors="replace") + "\n" + \
          (GREEN / "loopback-bearer.stderr").read_text(errors="replace")
    checked = feature.classify(raw)
    require(checked == green["classification"] and checked["clean"], "Run 002 classifier mismatch")
    require(r.audit(SOURCE, scratch, GREEN / "graph-after.stdout", env) == AUDIT,
            "cached graph mismatch")
    require({d.name: previous.inventory(r, d) for d in (RED, GREEN)} == original,
            "prior receipt drift in preflight")
    markers = [line for line in raw.splitlines() if re.fullmatch(
        r"LOOPBACK_REVOCATION reader=(?:complete|noResponse|transportClosed|cancelled) siblingActive=true", line)]
    receipt = {"status": "READY_TO_ATTEMPT_NOT_QUALIFIED", "sdk": SDK, "tree": TREE,
               "lock": LOCK, "swift": swift, "arch": "x86_64", "configuration": "debug",
               "verified_run002_stage_log_pairs": 4,
               "run002_summary_sha256": original[GREEN.name]["summary.json"],
               "run002_stdout_sha256": rec["stdout_sha256"],
               "run002_stderr_sha256": rec["stderr_sha256"],
               "run002_revocation_markers": markers,
               "run002_named_pass_lines": [line for line in raw.splitlines()
                    if any(line.startswith("✔ Test " + name + " ") for name in feature.EXPECTED)],
               "network_isolated": False, "build_free_bytes": r.free(ROOT),
               "capacity_preflight": entry_capacity,
               "expected_functions": len(EXPECTED), "expected_cases": sum(EXPECTED.values())}
    print(json.dumps(receipt, indent=2))
    if not args.execute:
        return 0
    # Recheck after the potentially lengthy read-only receipt/graph checks.
    execution_capacity = capacity()
    print(json.dumps({"phase": "capacity-before-execute", **execution_capacity}, indent=2))
    require(execution_capacity["minimum_free_bytes"] >= entry_floor,
            f"less than {args.entry_free_gib} GiB entry headroom before execution")
    receipt["capacity_before_execute"] = execution_capacity
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for name in ("home", "tmp"):
        (OUT / name).mkdir()
    env["HOME"], env["TMPDIR"], env["XDG_CACHE_HOME"] = (
        str(OUT / "home"), str(OUT / "tmp"), str(cache))
    (OUT / "preflight.json").write_text(json.dumps(receipt, indent=2) + "\n")
    (OUT / "predecessor-receipts.json").write_text(json.dumps(original, indent=2) + "\n")
    result = {**receipt, "status": "HOLD", "pre_audit": "NOT_RUN",
              "post_audit": "NOT_RUN", "test_exit": None}
    def stage(command, name, seconds):
        return r.run_owned(command, name, seconds, SOURCE, OUT, env)
    try:
        if stage(graph, "graph-before", 300):
            return 1
        result["pre_audit"] = r.audit(SOURCE, scratch, OUT / "graph-before.stdout", env)
        pattern = "|".join(re.escape(name.split("(")[0]) for name in EXPECTED)
        command = ["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c",
                   "debug", "--filter", pattern]
        code = stage(command, "regression", 5400)
        result["test_exit"] = code
        result["actual_test_exit"] = previous.read_json(OUT / "regression.json")["exit"]
        output = (OUT / "regression.stdout").read_text(errors="replace") + "\n" + \
                 (OUT / "regression.stderr").read_text(errors="replace")
        result["classification"] = classify(output)
        if code not in (75, 124, 130) and not r._cancelled and min(
                r.free(Path("/")), r.free(SOURCE), r.free(OUT)) >= r.GUARD:
            if stage(graph, "graph-after", 300) == 0:
                result["post_audit"] = r.audit(SOURCE, scratch, OUT / "graph-after.stdout", env)
        if code == 0 and not r._cancelled and result["classification"]["clean"] and \
                result["pre_audit"] == result["post_audit"] == AUDIT:
            previous.verified_receipt(r, OUT, "regression", command, 0)
            previous.verified_receipt(r, OUT, "graph-before", graph, 0)
            previous.verified_receipt(r, OUT, "graph-after", graph, 0)
            result["status"] = "PASS_SCOPED_PENDING_REVIEW"
            return 0
        return code if code > 0 else 1
    finally:
        result["prior_receipts_unchanged"] = \
            {d.name: previous.inventory(r, d) for d in (RED, GREEN)} == original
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
