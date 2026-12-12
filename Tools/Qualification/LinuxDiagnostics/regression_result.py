#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fail-closed Swift Testing 6.4.2 log interpretation and read-only Run 005 review."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

TESTS = (
    "nativeHTTPTaskStatusNotificationsUseOwnedListenStreams",
    "nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose",
    "boundReadinessClosesAcceptedSubscriptionChannelsAndListener",
    "tlsLifecycleWhileAnotherHTTPSSubscriptionIsOpen",
    "nativeTLSPeerProcessExitCancelsBeforeResponseHead",
)
PARAMETERIZED = TESTS[2]
DURATION = r"[0-9]+(?:\.[0-9]+)? seconds?"
AUDIT = "MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS"
SDK = "a64f5a093b7cb71b02c1566f5047bb0590121e5e"
TREE = "9222669eb60887d72afa12275835325902b6e567"
LOCK = "2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def classify(name, output):
    """Require the exact clean aggregate, expected case count and join witnesses."""
    require(name in TESTS, "unexpected test identity")
    parameterized = name == PARAMETERIZED
    title = name + ("(tls:)" if parameterized else "()")
    expected = title + (" with 2 test cases" if parameterized else "")
    lines = output.splitlines()
    passed = [line for line in lines if re.fullmatch(
        r"✔ Test " + re.escape(expected) + r" passed after " + DURATION + r"\.", line)]
    failed = any(re.match(r"✘ Test " + re.escape(title) +
                          r"(?: with [0-9]+ test cases?)? failed after ", line) for line in lines)
    totals = [line for line in lines if re.fullmatch(
        r"✔ Test run with 1 test in 1 suite passed after " + DURATION + r"\.", line)]
    # Reject multiple runs, cancellation/skip, warning/known-issue markers and
    # other aggregate failure lines; absence of a match is HOLD, never PASS.
    starts = sum(line == "◇ Test run started." for line in lines)
    other_outcomes = any(line.startswith(("✘ ", "↷ ")) or
                         re.search(r"\b(?:known issues?|was cancelled|skipped)\b", line)
                         for line in lines if line.startswith(("✔ ", "✘ ", "↷ ", "◇ ")))
    joins = {tls: sum(line.startswith("LIFECYCLE_PHASE tls="+tls+" ") and
                      line.endswith(" service.and.client.joined") for line in lines)
             for tls in ("false", "true")} if parameterized else {}
    join_ok = not parameterized or joins == {"false": 1, "true": 1}
    return {"named_pass": len(passed) == 1, "named_fail": failed,
            "parameter_join_receipts": join_ok, "parameter_joins": joins,
            "clean_run_pass": len(totals) == 1 and starts == 1 and not other_outcomes,
            "named_pass_line": passed[0] if len(passed) == 1 else None}


def read_json(path):
    def unique(pairs):
        data = {}
        for k, v in pairs:
            require(k not in data, "duplicate JSON key")
            data[k] = v
        return data
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inventory(directory):
    return {p.name: sha(p) for p in sorted(directory.iterdir()) if p.is_file()}


def reconcile(run):
    """Verify historical receipts, not live dependencies or another execution."""
    run = run.resolve(strict=True)
    require(run.name == "rc1-linux-run-005-regression", "wrong run directory")
    original = inventory(run)
    summary = read_json(run / "summary.json")
    require(summary["status"] == "HOLD" and summary["sdk"] == SDK and summary["tree"] == TREE
            and summary["lock"] == LOCK and summary["configuration"] == "debug"
            and "Swift version 6.4.2 (swift-6.4.2-RELEASE)" in summary["swift"]
            and "Target: x86_64-unknown-linux-gnu" in summary["swift"]
            and summary["pre_audit"] == summary["post_audit"] == AUDIT
            and summary["prior_receipts_unchanged"] is True
            and summary["scratch_reused_from"] == "run-002"
            and summary["network_isolated"] is False and set(summary["tests"]) == set(TESTS),
            "original summary identity mismatch")
    predecessors = [run.parent / name for name in ("rc1-linux-run-002", "rc1-linux-run-003-signal",
                                                   "rc1-linux-run-004-green")]
    prior = {str(d): inventory(d) for d in predecessors}
    require(prior == read_json(run / "predecessor-receipts.json"), "predecessor receipt drift")
    common = ["--package-path", "/workspaces/rc1-diagnostic-source",
              "--scratch-path", "/workspaces/rc1-linux-run-002/scratch",
              "--cache-path", "/workspaces/rc1-linux-run-002/cache", "--disable-automatic-resolution"]

    def receipt(label, command):
        rec = read_json(run / (label+".json"))
        require(rec["stage"] == label and rec["command"] == command and rec["exit"] == 0
                and rec["reason"] == "completed" and rec["cleanup"] == "JOINED"
                and rec["error_type"] is None and rec["minimum_sampled_free_bytes"] >= 4 * 1024**3,
                "stage receipt mismatch: "+label)
        for stream in ("stdout", "stderr"):
            require(original[label+"."+stream] == rec[stream+"_sha256"], "log hash mismatch: "+label)
        return rec

    graph = ["swift", "package", *common, "show-dependencies", "--format", "json"]
    for label in ("graph-before", "graph-after"):
        receipt(label, graph)
    results = {}
    for i, name in enumerate(TESTS, 1):
        label = f"{i:02d}-{name}"
        receipt(label, ["swift", "test", *common, "--jobs", "2", "--no-parallel", "-c", "debug", "--filter", name])
        row = summary["tests"][name]
        require(row["exit"] == row["actual_exit"] == 0 and row["reason"] == "completed"
                and row["cleanup"] == "JOINED" and row["named_fail"] is False
                and row["parameter_join_receipts"] is True
                and row["named_pass"] is (name != PARAMETERIZED)
                and row["status"] == ("HOLD" if name == PARAMETERIZED else "PASS_SCOPED_PENDING_REVIEW"),
                "original classification mismatch: "+name)
        observed = classify(name, (run / (label+".stdout")).read_text(encoding="utf-8"))
        ok = (observed["named_pass"] and not observed["named_fail"] and
              observed["parameter_join_receipts"] and observed["clean_run_pass"])
        results[name] = {"status": "PASS_SCOPED_PENDING_REVIEW" if ok else "HOLD", **observed}
    require(inventory(run) == original and {str(d): inventory(d) for d in predecessors} == prior,
            "receipts changed during read-only reconciliation")
    passed = sum(row["status"] == "PASS_SCOPED_PENDING_REVIEW" for row in results.values())
    return {"status": "PASS_SCOPED_PENDING_REVIEW" if passed == len(TESTS) else "HOLD",
            "scope": "OFFLINE_RECEIPT_RECLASSIFICATION_ONLY", "original_status": summary["status"],
            "sdk": SDK, "tree": TREE, "lock": LOCK, "test_functions_passed": passed,
            "expected_test_functions": len(TESTS), "verified_stage_log_pairs": 7,
            "historical_audits": AUDIT, "original_and_predecessor_receipts_unchanged": True,
            "original_summary_sha256": original["summary.json"], "tests": results}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--run", required=True, type=Path)
    a = p.parse_args()
    result = reconcile(a.run)
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return 0 if result["status"] == "PASS_SCOPED_PENDING_REVIEW" else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, OSError, TypeError) as error:
        print("HOLD:", str(error), file=sys.stderr)
        sys.exit(1)
