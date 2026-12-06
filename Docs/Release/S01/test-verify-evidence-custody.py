#!/usr/bin/env python3
"""Synthetic controls exercising the verifier without access to operator roots."""

from copy import deepcopy
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch
import zipfile


HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "verify-evidence-custody.py"
SPEC = importlib.util.spec_from_file_location("verify_custody", SCRIPT)
verifier = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(verifier)


class Controls(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.directory = Path(workspace.name).resolve()
        self.root = self.directory / "selected"
        self.root.mkdir()
        self.file = self.root / "receipt.log"
        self.data = b"synthetic stage exit 0\n"
        self.file.write_bytes(self.data)
        self.row = {
            "id": "T", "artifact_kind": "raw_log", "qualification": "RED_CONFIRMED",
            "candidate": {"commit": "a" * 40, "tree": "b" * 40}, "related_identities": [],
            "sources": [{"url": "synthetic"}], "raw_evidence": "PRIVATE_RAW_REPORTED",
            "filename": self.file.name, "expected_size_bytes": len(self.data),
            "expected_sha256": hashlib.sha256(self.data).hexdigest(),
            "related_records": [], "alias_filenames": [],
        }
        self.binding = {"record_id": "T", "root_id": "PRIVATE_RETURNS", "path": self.file.name}
        self.root_spec = {"path": str(self.root), "device": self.root.stat().st_dev, "volume_id": "synthetic-volume"}
        self.inventory = {"schema": "rc1-evidence-custody-v1",
                          "t02": {"root_ids": ["PRIVATE_RETURNS"]}, "records": [self.row]}
        self.plan = {
            "schema": "rc1-t02-plan-v1", "operator_confirmed": True,
            "admission": {"commit": "a" * 40, "tree": "b" * 40,
                          "receipt": "https://github.com/ThorFuchs/Swift-MCP-SDK/pull/11#issuecomment-1"},
            "inventory_sha256": "c" * 64, "roots": {"PRIVATE_RETURNS": self.root_spec},
            "requested_ids": ["T"], "bindings": [self.binding],
        }

    def check(self):
        return verifier.check_binding(self.row, self.binding, self.root_spec)

    def use_archive(self, path, kind):
        self.row.update(artifact_kind="historical_return_archive", filename=path.name,
                        expected_size_bytes=path.stat().st_size,
                        expected_sha256=hashlib.sha256(path.read_bytes()).hexdigest())
        self.binding.update(path=path.name, format=kind)

    def make_tar(self, names, linked=False):
        path = self.root / "return.tar.gz"
        with tarfile.open(path, "w:gz") as archive:
            for name in names:
                item = tarfile.TarInfo(name)
                if linked:
                    item.type = tarfile.SYMTYPE
                    item.linkname = "outside"
                    archive.addfile(item)
                else:
                    item.size = len(self.data)
                    archive.addfile(item, io.BytesIO(self.data))
        self.use_archive(path, "tar.gz")

    def test_exact_bytes_preserve_historical_red(self):
        result = self.check()
        self.assertEqual(result["decision"], "MATCH")
        self.assertEqual(result["historical_disposition"], "RED_CONFIRMED")
        self.assertEqual(result["before"], result["after"])

    def test_same_size_digest_mismatch(self):
        self.file.write_bytes(b"X" * len(self.data))
        self.assertEqual(self.check()["decision"], "MISMATCH")

    def test_size_mismatch(self):
        self.row["expected_size_bytes"] += 1
        self.assertEqual(self.check()["decision"], "MISMATCH")

    def test_unbound_bytes(self):
        self.row["expected_sha256"] = None
        result = self.check()
        self.assertEqual(result["decision"], "OBSERVED_UNBOUND")
        self.assertEqual(result["observed_sha256"], hashlib.sha256(self.data).hexdigest())

    def test_missing_and_unmapped(self):
        self.file.unlink()
        self.assertEqual(self.check()["decision"], "MISSING")
        self.plan["bindings"] = []
        self.assertEqual(verifier.collect(self.plan, {"T": self.row})[0]["decision"], "MISSING")

    def test_unavailable_root_is_distinct_from_missing_file(self):
        self.root_spec["path"] = str(self.directory / "unmounted")
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_explicit_no_path_decision_requires_reason_and_provenance(self):
        self.plan["record_decisions"] = {"T": {
            "decision": "NOT_APPLICABLE", "reason": "synthetic decision", "locator": self.plan["admission"]["receipt"],
        }}
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)
        self.plan["bindings"] = []
        rows = verifier.validate_plan(self.plan, self.inventory)
        self.assertEqual(verifier.collect(self.plan, rows)[0]["decision"], "NOT_APPLICABLE")
        self.plan["record_decisions"]["T"]["locator"] = "local self-exemption"
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)

    def test_escape_and_unconfirmed_plan(self):
        self.binding["path"] = "../receipt.log"
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)
        self.binding["path"] = self.file.name
        self.plan["operator_confirmed"] = False
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)

    def test_file_parent_and_root_symlinks(self):
        link = self.root / "link"
        link.symlink_to(self.file)
        self.binding["path"] = link.name
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")
        parent = self.root / "parent"
        parent.symlink_to(self.directory, target_is_directory=True)
        self.binding["path"] = "parent/selected/receipt.log"
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")
        self.root_spec["path"] = str(parent / "selected")
        self.binding["path"] = self.file.name
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_fifo_refused_without_blocking(self):
        fifo = self.root / "pipe"
        os.mkfifo(fifo)
        self.binding["path"] = fifo.name
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_changed_device_and_mutated_file(self):
        self.root_spec["device"] += 1
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")
        self.root_spec["device"] -= 1
        original = verifier.digest_stream

        def mutate(stream, limit=None):
            value = original(stream, limit)
            with self.file.open("ab") as writer:
                writer.write(b"changed")
            return value

        with patch.object(verifier, "digest_stream", mutate):
            self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_hardlink_cannot_attribute_two_records(self):
        other = self.root / "same.log"
        os.link(self.file, other)
        second = dict(self.binding, record_id="U", path=other.name)
        self.plan["bindings"].append(second)
        self.plan["requested_ids"].append("U")
        two = dict(self.row, id="U", filename=other.name)
        results = verifier.collect(self.plan, {"T": self.row, "U": two})
        self.assertEqual([x["decision"] for x in results], ["AMBIGUOUS", "AMBIGUOUS"])

    def test_renamed_file_requires_reason(self):
        self.binding["path"] = "transfer.log"
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)
        self.binding["rename_reason"] = "synthetic receipt ties name to digest"
        self.assertIn("T", verifier.validate_plan(self.plan, self.inventory))

    def test_archive_plan_requires_named_members(self):
        self.make_tar(["metadata/receipt.json"])
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)
        self.binding["members"] = {"metadata/receipt.json": None}
        self.assertIn("T", verifier.validate_plan(self.plan, self.inventory))

    def test_operator_budget_refuses_large_file_without_streaming(self):
        self.binding["max_bytes"] = len(self.data) - 1
        with patch.object(verifier, "digest_stream") as digest:
            self.assertEqual(self.check()["decision"], "UNAVAILABLE")
            digest.assert_not_called()

    def test_archive_header_and_named_member(self):
        self.make_tar(["metadata/receipt.json"])
        self.binding["members"] = {"metadata/receipt.json": hashlib.sha256(self.data).hexdigest()}
        result = self.check()
        self.assertEqual(result["decision"], "MATCH")
        self.assertEqual(result["members"]["provenance"][0]["state"], "MATCH")

    def test_tar_root_and_dot_prefixed_members(self):
        path = self.root / "return.tar.gz"
        with tarfile.open(path, "w:gz") as archive:
            root = tarfile.TarInfo(".")
            root.type = tarfile.DIRTYPE
            archive.addfile(root)
            member = tarfile.TarInfo("./metadata/receipt.json")
            member.size = len(self.data)
            archive.addfile(member, io.BytesIO(self.data))
        self.use_archive(path, "tar.gz")
        self.binding["members"] = {"metadata/receipt.json": hashlib.sha256(self.data).hexdigest()}
        result = self.check()
        self.assertEqual(result["decision"], "MATCH")
        self.assertEqual(result["members"]["provenance"][0]["raw_name"], "./metadata/receipt.json")
        self.assertEqual(result["members"]["provenance"][0]["state"], "MATCH")

    def test_tar_dot_prefix_cannot_hide_unsafe_paths_or_collisions(self):
        for names in (["./receipt.json", "receipt.json"], ["./../receipt.json"],
                      ["././receipt.json"], ["/receipt.json"], ["."]):
            with self.subTest(names=names):
                self.make_tar(names)
                self.binding["members"] = {"receipt.json": None}
                self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_dot_prefixed_tar_links_are_rejected(self):
        self.make_tar(["./receipt.json"], linked=True)
        self.binding["members"] = {"receipt.json": None}
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_dot_prefixed_tar_devices_and_hard_links_are_rejected(self):
        path = self.root / "return.tar.gz"
        for kind in (tarfile.CHRTYPE, tarfile.BLKTYPE, tarfile.FIFOTYPE, tarfile.LNKTYPE):
            with self.subTest(kind=kind):
                with tarfile.open(path, "w:gz") as archive:
                    member = tarfile.TarInfo("./receipt.json")
                    member.type = kind
                    member.linkname = "elsewhere"
                    archive.addfile(member)
                self.use_archive(path, "tar.gz")
                self.binding["members"] = {"receipt.json": None}
                self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_pax_sparse_tar_member_is_rejected(self):
        path = self.root / "return.tar.gz"
        with tarfile.open(path, "w:gz", format=tarfile.PAX_FORMAT) as archive:
            member = tarfile.TarInfo("./receipt.json")
            member.size = 1
            member.pax_headers = {"GNU.sparse.map": "0,1", "GNU.sparse.size": "1"}
            archive.addfile(member, io.BytesIO(b"x"))
        with tarfile.open(path, "r:gz") as archive:
            self.assertEqual(archive.next().sparse, [(0, 1)])
        self.use_archive(path, "tar.gz")
        self.binding["members"] = {"receipt.json": None}
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_empty_sparse_map_is_not_a_regular_tar_member(self):
        member = tarfile.TarInfo("receipt.json")
        member.sparse = []

        class FakeArchive:
            def __enter__(self): return self
            def __exit__(self, *args): return False
            def __iter__(self): return iter([member])
            def extractfile(self, _): return io.BytesIO(b"")

        with patch.object(verifier.tarfile, "open", return_value=FakeArchive()):
            with self.assertRaises(verifier.Refused):
                verifier.inspect_members(io.BytesIO(b""), "tar", {"receipt.json": None}, 0)

    def test_sparse_root_directory_is_rejected(self):
        member = tarfile.TarInfo(".")
        member.type = tarfile.DIRTYPE
        member.sparse = []

        class FakeArchive:
            def __enter__(self): return self
            def __exit__(self, *args): return False
            def __iter__(self): return iter([member])

        with patch.object(verifier.tarfile, "open", return_value=FakeArchive()):
            with self.assertRaises(verifier.Refused):
                verifier.inspect_members(io.BytesIO(b""), "tar", {"receipt.json": None}, 0)

    def test_uncompressed_tar_dot_prefix(self):
        path = self.root / "return.tar"
        with tarfile.open(path, "w") as archive:
            member = tarfile.TarInfo("./receipt.json")
            member.size = len(self.data)
            archive.addfile(member, io.BytesIO(self.data))
        self.use_archive(path, "tar")
        self.binding["members"] = {"receipt.json": None}
        result = self.check()
        self.assertEqual(result["decision"], "MATCH")
        self.assertEqual(result["members"]["provenance"][0]["raw_name"], "./receipt.json")

    def test_tar_duplicate_root_markers_are_rejected(self):
        path = self.root / "return.tar.gz"
        with tarfile.open(path, "w:gz") as archive:
            for name in (".", "./"):
                root = tarfile.TarInfo(name)
                root.type = tarfile.DIRTYPE
                archive.addfile(root)
        self.use_archive(path, "tar.gz")
        self.binding["members"] = {"receipt.json": None}
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_tar_root_directory_with_data_is_rejected(self):
        path = self.root / "return.tar.gz"
        with tarfile.open(path, "w:gz") as archive:
            root = tarfile.TarInfo(".")
            root.type = tarfile.DIRTYPE
            root.size = 1
            archive.addfile(root, io.BytesIO(b"x"))
        self.use_archive(path, "tar.gz")
        self.binding["members"] = {"receipt.json": None}
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_zip_dot_prefix_remains_rejected(self):
        path = self.root / "return.zip"
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr("./receipt.json", self.data)
        self.use_archive(path, "zip")
        self.binding["members"] = {"receipt.json": None}
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_missing_and_wrong_provenance_member(self):
        self.make_tar(["receipt.json"])
        self.binding["members"] = {"missing.json": None, "receipt.json": "a" * 64}
        result = self.check()
        self.assertEqual(result["decision"], "UNAVAILABLE")
        self.assertEqual(result["byte_comparison"], "MATCH")
        self.assertEqual({x["state"] for x in result["members"]["provenance"]}, {"MISSING", "MISMATCH"})

    def test_archive_rejects_duplicate_unsafe_and_link_members(self):
        for names, linked in [(["receipt", "receipt"], False), (["../escape"], False), (["link"], True)]:
            with self.subTest(names=names):
                self.make_tar(names, linked)
                self.assertEqual(self.check()["decision"], "UNAVAILABLE")
        self.assertFalse((self.directory / "escape").exists())

    def test_archive_budget(self):
        self.make_tar(["receipt"])
        with patch.object(verifier, "MAX_DECODED", 8):
            self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_zip_headers_and_no_links(self):
        path = self.root / "return.zip"
        with zipfile.ZipFile(path, "w") as archive:
            archive.writestr("receipt.json", self.data)
        self.use_archive(path, "zip")
        self.assertEqual(self.check()["decision"], "MATCH")
        with zipfile.ZipFile(path, "w") as archive:
            entry = zipfile.ZipInfo("link")
            entry.create_system = 3
            entry.external_attr = (stat.S_IFLNK | 0o777) << 16
            archive.writestr(entry, "receipt.json")
        self.use_archive(path, "zip")
        self.assertEqual(self.check()["decision"], "UNAVAILABLE")

    def test_duplicate_mapping_and_json_fields(self):
        self.plan["bindings"].append(dict(self.binding))
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)
        with self.assertRaises(verifier.Refused):
            verifier.strict_json('{"record":"one","record":"two"}')

    def test_ci_run_attempt_binding(self):
        row = dict(self.row, id="CI-H-ART-42", artifact_kind="git_actions_artifact")
        ci = {"id": "CI-H-99-A1", "artifact_kind": "git_actions_run",
              "ci": {"run_id": 99, "attempt": 1}, "related_records": ["CI-H-ART-42"]}
        self.inventory["records"] = [row, ci]
        self.binding.update(record_id=row["id"], format="zip",
                            ci={"run_id": 99, "attempt": 1, "artifact_id": 42}, members={"ci/receipt.json": None})
        self.plan["requested_ids"] = [row["id"]]
        self.assertIn(row["id"], verifier.validate_plan(self.plan, self.inventory))
        self.binding["ci"]["attempt"] = 2
        with self.assertRaises(verifier.Refused):
            verifier.validate_plan(self.plan, self.inventory)

    def test_cli_binds_git_inventory_retains_ledger_and_refuses_overwrite(self):
        repo = self.directory / "sdk"
        repo.mkdir()

        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *args], stderr=subprocess.PIPE).decode().strip()

        git("init")
        file = repo / verifier.INVENTORY
        file.parent.mkdir(parents=True)
        self.inventory["records"].append(dict(self.row, id="UNREQUESTED"))
        payload = json.dumps(self.inventory).encode()
        file.write_bytes(payload)
        git("add", verifier.INVENTORY)
        git("-c", "user.name=Control", "-c", "user.email=control@example.invalid",
            "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null", "commit", "-m", "synthetic")
        plan = deepcopy(self.plan)
        plan["admission"].update(commit=git("rev-parse", "HEAD"), tree=git("rev-parse", "HEAD^{tree}"))
        plan["inventory_sha256"] = hashlib.sha256(payload).hexdigest()
        plan_path = self.directory / "plan.json"
        plan_path.write_text(json.dumps(plan))
        ledger = self.directory / "ledger.json"
        command = [sys.executable, str(SCRIPT), "--sdk-git", str(repo), "--plan", str(plan_path),
                   "--private-ledger", str(ledger)]
        result = subprocess.run(command, capture_output=True, check=True)
        original = ledger.read_bytes()
        self.assertNotIn(str(self.root), result.stdout.decode())
        summary = json.loads(result.stdout)
        self.assertEqual(summary["ledger_sha256"], hashlib.sha256(original).hexdigest())
        self.assertEqual(summary["coverage"]["lookup_record_count"], 2)
        self.assertEqual(summary["coverage"]["requested_ids"], ["T"])
        self.assertEqual(summary["coverage"]["unrequested_ids"], ["UNREQUESTED"])
        self.assertEqual(json.loads(original)["coverage"], summary["coverage"])
        self.assertEqual(stat.S_IMODE(ledger.stat().st_mode), 0o600)
        self.assertEqual(subprocess.run(command, capture_output=True).returncode, 2)
        self.assertEqual(ledger.read_bytes(), original)
        plan["inventory_sha256"] = "a" * 64
        plan_path.write_text(json.dumps(plan))
        invalid = self.directory / "invalid.json"
        self.assertEqual(subprocess.run(command[:-1] + [str(invalid)], capture_output=True).returncode, 2)
        self.assertFalse(invalid.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
