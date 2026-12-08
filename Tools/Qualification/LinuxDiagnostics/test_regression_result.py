# SPDX-License-Identifier: Apache-2.0
import json
from pathlib import Path
import tempfile
import unittest
from regression_result import classify, reconcile, inventory, sha, AUDIT, SDK, TREE, LOCK, PARAMETERIZED, TESTS


def fixture(title, *, joins="", aggregate="✔ Test run with 1 test in 1 suite passed after 1.234 seconds."):
    return "◇ Test run started.\n" + joins + title + "\n" + aggregate + "\n"


PARAM_PASS = f"✔ Test {PARAMETERIZED}(tls:) with 2 test cases passed after 1.234 seconds."
JOINS = "LIFECYCLE_PHASE tls=false 0.1 seconds service.and.client.joined\nLIFECYCLE_PHASE tls=true 0.2 seconds service.and.client.joined\n"


class ResultTests(unittest.TestCase):
    def accepted(self, name, text):
        result = classify(name, text)
        return result["named_pass"] and not result["named_fail"] and result["parameter_join_receipts"] and result["clean_run_pass"]

    def test_ordinary_pass(self):
        self.assertTrue(self.accepted(TESTS[0], fixture(f"✔ Test {TESTS[0]}() passed after 1.234 seconds.")))

    def test_parameterized_pass(self):
        self.assertTrue(self.accepted(PARAMETERIZED, fixture(PARAM_PASS, joins=JOINS)))

    def test_wrong_case_count(self):
        for count in ("1 test case", "3 test cases"):
            self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS.replace("2 test cases", count), joins=JOINS)))

    def test_missing_tls_join(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS, joins=JOINS.splitlines()[0]+"\n")))

    def test_duplicate_join(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS, joins=JOINS+JOINS)))

    def test_missing_named_pass(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture("", joins=JOINS)))

    def test_failed_parameterized(self):
        result = classify(PARAMETERIZED, fixture(PARAM_PASS.replace("✔", "✘").replace("passed", "failed"), joins=JOINS))
        self.assertTrue(result["named_fail"])
        self.assertFalse(result["named_pass"])

    def test_known_issue_not_clean_pass(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS[:-1]+" with 1 known issue.", joins=JOINS)))

    def test_missing_or_wrong_aggregate(self):
        for aggregate in ("", "✔ Test run with 0 tests in 0 suites passed after 0.001 seconds."):
            self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS, joins=JOINS, aggregate=aggregate)))

    def test_repeated_named_pass(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS+"\n"+PARAM_PASS, joins=JOINS)))

    def test_wrong_test_name(self):
        self.assertFalse(self.accepted(TESTS[0], fixture(f"✔ Test {TESTS[1]}() passed after 1.234 seconds.")))

    def test_skip_not_clean_pass(self):
        self.assertFalse(self.accepted(PARAMETERIZED, fixture(PARAM_PASS, joins=JOINS+f"↷ Test {PARAMETERIZED}(tls:) skipped.\n")))


class ReceiptTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.run = root / "rc1-linux-run-005-regression"
        self.run.mkdir()
        self.priors = [root / n for n in ("rc1-linux-run-002", "rc1-linux-run-003-signal", "rc1-linux-run-004-green")]
        for p in self.priors:
            p.mkdir()
            (p / "summary.json").write_text("{}\n")
        self.write("predecessor-receipts.json", {str(p): inventory(p) for p in self.priors})
        self.common = ["--package-path", "/workspaces/rc1-diagnostic-source",
                       "--scratch-path", "/workspaces/rc1-linux-run-002/scratch",
                       "--cache-path", "/workspaces/rc1-linux-run-002/cache", "--disable-automatic-resolution"]
        graph = ["swift", "package", *self.common, "show-dependencies", "--format", "json"]
        for label in ("graph-before", "graph-after"):
            self.stage(label, graph, "{}\n")
        rows = {}
        for i, name in enumerate(TESTS, 1):
            parameterized = name == PARAMETERIZED
            rows[name] = {"status": "HOLD" if parameterized else "PASS_SCOPED_PENDING_REVIEW",
                          "exit": 0, "actual_exit": 0, "reason": "completed", "cleanup": "JOINED",
                          "named_pass": not parameterized, "named_fail": False, "parameter_join_receipts": True}
            output = fixture(PARAM_PASS, joins=JOINS) if parameterized else fixture(f"✔ Test {name}() passed after 1.234 seconds.")
            self.stage(f"{i:02d}-{name}", ["swift", "test", *self.common, "--jobs", "2", "--no-parallel", "-c", "debug", "--filter", name], output)
        self.write("summary.json", {"status": "HOLD", "sdk": SDK, "tree": TREE, "lock": LOCK,
                                    "configuration": "debug", "swift": "Swift version 6.4.2 (swift-6.4.2-RELEASE)\nTarget: x86_64-unknown-linux-gnu",
                                    "pre_audit": AUDIT, "post_audit": AUDIT, "prior_receipts_unchanged": True,
                                    "scratch_reused_from": "run-002", "network_isolated": False, "tests": rows})

    def write(self, name, value):
        (self.run / name).write_text(json.dumps(value)+"\n", encoding="utf-8")

    def stage(self, label, command, output):
        (self.run / (label+".stdout")).write_text(output, encoding="utf-8")
        (self.run / (label+".stderr")).write_bytes(b"")
        self.write(label+".json", {"stage": label, "command": command, "exit": 0,
                                  "reason": "completed", "cleanup": "JOINED", "error_type": None,
                                  "minimum_sampled_free_bytes": 20*1024**3,
                                  "stdout_sha256": sha(self.run / (label+".stdout")),
                                  "stderr_sha256": sha(self.run / (label+".stderr"))})

    def test_receipt_reclassification_is_read_only(self):
        before = inventory(self.run)
        result = reconcile(self.run)
        self.assertEqual(result["status"], "PASS_SCOPED_PENDING_REVIEW")
        self.assertEqual(result["test_functions_passed"], 5)
        self.assertEqual(before, inventory(self.run))

    def test_log_hash_mismatch(self):
        (self.run / ("03-"+PARAMETERIZED+".stdout")).write_text("tampered")
        with self.assertRaisesRegex(ValueError, "log hash mismatch"):
            reconcile(self.run)

    def test_prior_receipt_drift(self):
        (self.priors[0] / "summary.json").write_text("changed")
        with self.assertRaisesRegex(ValueError, "predecessor receipt drift"):
            reconcile(self.run)


if __name__ == "__main__":
    unittest.main()
