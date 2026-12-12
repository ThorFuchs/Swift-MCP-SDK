#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only, exact Run 003 multi-run receipt reconciliation. No SDK execution."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

SDK = "20cecb85a0d8e3112e2176a92f8cfaa2366e6eab"
TREE = "0cdbe7493b7109a34b74b1620e8fe587ccc16301"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
SWIFT = "Swift version 6.4.2 (swift-6.4.2-RELEASE)\nTarget: x86_64-unknown-linux-gnu"
ORIGINAL = "2ecd14f76c821ecb6677780aafd7b3045e5e403c0f3a5f5e0006984283398c01"
RED = "rc1-loopback-feature-001-debug"
GREEN = "rc1-loopback-feature-002-debug"
RUN = "rc1-loopback-feature-003-regression-debug"
RED_SUMMARY = "9226c0a52cc186ab0e660824104222ed11c009055c6fffcb0b8a4549ed9adbcc"
GREEN_SUMMARY = "2c3523f86bf9e9269108a80ac351c84552a157f69e8068d1b94ceeccf3956c62"
GREEN_LOGS = ("db984cc3c42147bb05c131a8edd86e95d66a4e9eef7ad3bf3eb499779b338afb",
              "a30372827037c31d8b4972932a0fa97f2daba8bb7dc1325268777a0f4bd6fe13")
EMPTY = hashlib.sha256(b"").hexdigest()
STAGE_HASHES = {
    "graph-before": ("8f02f783c3b382a2b305a825be2e7e903caeccc9651c19feb98c863aa051bc10", EMPTY),
    "regression": ("df659e9f42fbe5c79181c59a8605a550142421cbb63d88851f7a58c43272ba43",
                   "94d2324a2f73a436d091b92c7468fc9355a626c7475370b7c8bc3154cfb62366"),
    "graph-after": ("b134ec4d9483c9d6ffc3210b342cdbc846f0434f70ad40ae0c24c5383b579b5c", EMPTY),
}
MINIMUMS = {"graph-before": 14679834624, "regression": 14680104960, "graph-after": 14680256512}
GUARD = 4 * 1024**3
# Source-reviewed target membership; order follows the observed runner boundaries.
GROUPS = (
    ("MCPHTTPTests", 1, {
        "nativeTLSValidatesTrustAndServesProtectedMetadata()": 1,
        "nativeTLSAuthorizationChallengesScopesAndCredentialRedaction()": 1,
        "nativeTLSCatalogScopeChallengePrecedesProviderEffects()": 1,
        "nativeTLSVerifiedPrincipalOverridesClientInfoAcrossRequests()": 1,
        "nativeHTTPListenerJSONAndModernMethodFailures()": 1,
        "nativeHTTPHostOriginAndProxySpoofing()": 1,
        "nativeHTTPConfigurationRejectsAccidentalExposureAndDuplicateRun()": 1,
        "nativeHTTPDuplicateHostAndMirrorsHaveIndependentRejections()": 1,
    }),
    ("MCPHTTPClientTests", 1, {
        "aChallengeIsAnsweredAndTheRequestSentOnceMore()": 1,
        "aRequestIsRetriedAtMostOnce()": 1,
        "aStepUpMayFollowAFirstAuthorization()": 1,
        "noRetryWithoutNewCredentials()": 1,
    }),
    ("MCPHTTPAuthorizationTests", 0, {
        "malformedBearerRequestReturns400BeforeVerifier(_:)": 8,
        "duplicateCredentialsNeverSelectAWinningToken()": 1,
        "missingAndUnsupportedCredentialsGetAnUnadorned401Challenge()": 1,
        "invalidVerifiedTokenRemains401AndScopeDenialRemains403()": 1,
        "authorizationByteCeilingIsCheckedBeforeVerification()": 1,
        "policyDoesNotConvertVerifierCancellationIntoAnHTTPDenial()": 1,
    }),
)
DURATION = r"[0-9]+(?:\.[0-9]+)? seconds?"
START = "◇ Test run started."
END = re.compile(r"✔ Test run with (\d+) tests in (\d+) suites? passed after " + DURATION + r"\.")
OBSERVED_BOUNDARIES = [
    [1, START],
    [37, "✔ Test run with 8 tests in 1 suite passed after 33.530 seconds."],
    [38, START],
    [51, "✔ Test run with 4 tests in 1 suite passed after 0.026 seconds."],
    [52, START],
    [75, "✔ Test run with 6 tests in 0 suites passed after 0.018 seconds."],
]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    require(path.is_file() and not path.is_symlink(), "invalid receipt file")
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_json(path):
    def unique(pairs):
        data = {}
        for k, v in pairs:
            require(k not in data, "duplicate JSON key")
            data[k] = v
        return data
    require(path.is_file() and not path.is_symlink(), "invalid JSON receipt")
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def inventory(directory):
    require(directory.is_dir() and directory.resolve(strict=True) == directory,
            "unexpected receipt directory")
    result = {}
    for p in sorted(directory.iterdir()):
        require(not p.is_symlink(), "unexpected receipt symlink")
        if p.is_file():
            result[p.name] = sha(p)
        else:
            require(p.is_dir(), "unexpected receipt entry")
    return result


def event(line):
    return line.startswith(("◇ ", "✔ ", "✘ ", "↷ "))


def classify(stdout, stderr):
    require(not any(event(line) for line in stderr.splitlines()),
            "unexpected testing events on stderr")
    results, boundaries = [], []
    active = None
    all_passes = {}
    for i, line in enumerate(stdout.splitlines(), 1):
        if event(line):
            require(not line.startswith(("✘ ", "↷ ")) and not re.search(
                r"\b(?:known issues?|was cancelled|skipped)\b", line),
                "adverse test outcome")
        if line == START:
            require(active is None and len(results) < len(GROUPS), "unexpected run start")
            active = {}
            boundaries.append([i, line])
        elif line.startswith("✔ Test run"):
            match = END.fullmatch(line)
            require(active is not None and match is not None, "invalid aggregate")
            target, suites, expected = GROUPS[len(results)]
            require((int(match[1]), int(match[2])) == (len(expected), suites),
                    "aggregate count/suite mismatch: " + target)
            require(set(active) == set(expected), "wrong test membership: " + target)
            boundaries.append([i, line])
            require(not set(active).intersection(all_passes), "repeated test across runs")
            all_passes.update(active)
            results.append({"target_membership": target, "functions": len(expected),
                            "cases": sum(expected.values()), "suites": suites,
                            "aggregate": line, "named_pass_lines": active})
            active = None
        elif line.startswith("✔ Test "):
            require(active is not None, "test pass outside a run")
            expected = GROUPS[len(results)][2]
            hits = [name for name, count in expected.items() if re.fullmatch(
                r"✔ Test " + re.escape(name + (f" with {count} test cases" if count > 1 else ""))
                + r" passed after " + DURATION + r"\.", line)]
            require(len(hits) == 1 and hits[0] not in active, "unexpected or repeated named pass")
            active[hits[0]] = line
        elif event(line):
            require(active is not None, "testing event outside run")
            require(not line.startswith(("◇ Test run", "✔ Test run")), "unrecognized boundary")
    require(active is None and len(results) == 3, "missing or extra run")
    return {"runs": results, "boundaries": boundaries, "named_pass_lines": all_passes,
            "functions": len(all_passes), "cases": sum(r["cases"] for r in results)}


def stage(directory, name, command, original):
    rec = read_json(directory / (name + ".json"))
    require(rec["stage"] == name and rec["command"] == command and
            rec["exit"] == 0 and rec["reason"] == "completed" and
            rec["cleanup"] == "JOINED" and rec["error_type"] is None and
            rec["minimum_sampled_free_bytes"] == MINIMUMS[name] >= GUARD,
            "stage receipt mismatch: " + name)
    for stream, expected in zip(("stdout", "stderr"), STAGE_HASHES[name]):
        require(original[name + "." + stream] == rec[stream + "_sha256"] == expected,
                "anchored stage log hash mismatch: " + name + "." + stream)


def reconcile(run):
    require(run.name == RUN and run.is_dir() and not run.is_symlink(), "wrong Run 003 path")
    run = run.resolve(strict=True)
    require(run.name == RUN, "wrong resolved run path")
    before = inventory(run)
    require(before["summary.json"] == ORIGINAL, "original summary hash mismatch")
    summary = read_json(run / "summary.json")
    require(summary["status"] == "HOLD" and summary["sdk"] == SDK and
            summary["tree"] == TREE and summary["lock"] == LOCK and
            summary["swift"] == SWIFT and summary["configuration"] == "debug" and
            summary["arch"] == "x86_64" and summary["network_isolated"] is False and
            summary["test_exit"] == summary["actual_test_exit"] == 0 and
            summary["pre_audit"] == summary["post_audit"] == AUDIT and
            summary["prior_receipts_unchanged"] is True and
            summary["expected_functions"] == 18 and summary["expected_cases"] == 25,
            "original summary identity mismatch")
    require(summary["verified_run002_stage_log_pairs"] == 4 and
            summary["run002_summary_sha256"] == GREEN_SUMMARY and
            (summary["run002_stdout_sha256"], summary["run002_stderr_sha256"]) == GREEN_LOGS and
            summary["run002_revocation_markers"] == ["LOOPBACK_REVOCATION reader=noResponse siblingActive=true"],
            "Run 002 historical references mismatch")
    prior = {name: inventory(run.parent / name) for name in (RED, GREEN)}
    require(prior == read_json(run / "predecessor-receipts.json"), "predecessor receipt drift")
    require(prior[RED]["summary.json"] == RED_SUMMARY and prior[GREEN]["summary.json"] == GREEN_SUMMARY and
            (prior[GREEN]["loopback-bearer.stdout"], prior[GREEN]["loopback-bearer.stderr"]) == GREEN_LOGS,
            "historical receipt anchor mismatch")
    require(prior[RED] == read_json(run.parent / GREEN / "predecessor-receipts.json"),
            "Run 001 custody mismatch in Run 002")
    common = ["--package-path", "/workspaces/rc1-loopback-feature-001-source",
              "--scratch-path", "/workspaces/" + RED + "/scratch",
              "--cache-path", "/workspaces/" + RED + "/cache", "--disable-automatic-resolution"]
    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]
    # Preserve the exact old filter order: OAuth, HTTP/TLS, client.
    names = [name for index in (2, 0, 1) for name in GROUPS[index][2]]
    pattern = "|".join(re.escape(name.split("(")[0]) for name in names)
    regression = ["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c",
                  "debug", "--filter", pattern]
    for name, command in (("graph-before", graph), ("regression", regression), ("graph-after", graph)):
        stage(run, name, command, before)
    checked = classify((run / "regression.stdout").read_text(encoding="utf-8"),
                       (run / "regression.stderr").read_text(encoding="utf-8"))
    require(checked["boundaries"] == OBSERVED_BOUNDARIES, "reported runner boundary mismatch")
    old = summary["classification"]
    require(old["named_pass_lines"] == checked["named_pass_lines"] and
            old["aggregate"] is old["one_run"] is old["adverse_test_outcome"] is old["clean"] is False,
            "historical classifier result mismatch")
    require(inventory(run) == before and
            {name: inventory(run.parent / name) for name in (RED, GREEN)} == prior,
            "receipts changed during read-only reconciliation")
    return {"status": "PASS_SCOPED_PENDING_REVIEW",
            "scope": "OFFLINE_RECEIPT_RECLASSIFICATION_ONLY",
            "sdk": SDK, "tree": TREE, "lock": LOCK, "original_status": summary["status"],
            "original_summary_sha256": ORIGINAL, "verified_stage_log_pairs": 3,
            "historical_audits": AUDIT, "original_and_predecessor_receipts_unchanged": True,
            "test_functions_passed": checked["functions"], "test_cases": checked["cases"],
            "run_count": len(checked["runs"]), "runs": checked["runs"]}


def self_test():
    parts = []
    for _, suites, expected in GROUPS:
        parts.append("\n".join([START] + [
            "✔ Test " + name + (f" with {count} test cases" if count > 1 else "") +
            " passed after 0.001 seconds." for name, count in expected.items()] +
            [f"✔ Test run with {len(expected)} tests in {suites} " +
             ("suite" if suites == 1 else "suites") + " passed after 1 second."]))
    good = "\n".join(parts)
    checked = classify(good, "Build complete!")
    require(checked["functions"] == 18 and checked["cases"] == 25, "positive fixture")
    cases = [
        (good.replace("8 test cases", "7 test cases"), ""),
        (good.replace("8 tests in 1 suite", "7 tests in 1 suite"), ""),
        (good.replace("6 tests in 0 suites", "6 tests in 1 suite"), ""),
        (good.replace("✔ Test nativeTLSVerified", "✘ Test nativeTLSVerified"), ""),
        (good + "\n" + START, ""),
        (good + "\n↷ Test other() skipped.", ""),
        (good.replace(START, "", 1), ""),
        (good + "\n" + parts[2], ""),
        (good.replace("nativeTLSValidatesTrustAndServesProtectedMetadata",
                      "aChallengeIsAnsweredAndTheRequestSentOnceMore", 1), ""),
        (good, START),
        (good.replace("✔ Test nativeHTTPHostOriginAndProxySpoofing() passed after 0.001 seconds.",
                      "✔ Test nativeHTTPHostOriginAndProxySpoofing() passed after 0.001 seconds.\n"
                      "✔ Test nativeHTTPHostOriginAndProxySpoofing() passed after 0.001 seconds."), ""),
    ]
    for stdout, stderr in cases:
        try:
            classify(stdout, stderr)
        except ValueError:
            continue
        raise ValueError("negative classifier control accepted")
    print("PASS_SYNTHETIC_MULTIRUN_CLASSIFIER_ONLY: 12 controls")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--self-test", action="store_true")
    group.add_argument("--run", type=Path)
    args = parser.parse_args()
    if args.self_test:
        self_test()
    else:
        print(json.dumps(reconcile(args.run), indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, TypeError, OSError) as exc:
        print("HOLD:", str(exc), file=sys.stderr)
        sys.exit(1)
