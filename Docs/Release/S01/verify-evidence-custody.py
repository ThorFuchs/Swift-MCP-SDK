#!/usr/bin/env python3
"""Open only explicitly mapped S01-T02 files and return a custody ledger."""

import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import gzip
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
import tarfile
import zipfile


SCHEMA = "rc1-t02-ledger-v1"
INVENTORY = "Docs/Release/S01/evidence-custody-inventory.json"
VERSION = "1.3"
BYTE_KINDS = {
    "historical_return_archive", "metadata_return", "git_bundle", "raw_log",
    "prepared_launcher", "diagnostic_record", "git_actions_artifact", "missing_evidence",
}
FORMATS = {"tar", "tar.gz", "zip"}
ARCHIVE_KINDS = {"historical_return_archive", "metadata_return", "git_actions_artifact"}
REVIEW_RECEIPT = re.compile(
    r"https://github\.com/ThorFuchs/Swift-MCP-SDK/(?:pull|issues)/\d+#(?:issuecomment|pullrequestreview)-\d+"
)
NOFOLLOW = os.O_NOFOLLOW | os.O_CLOEXEC
DIRECTORY = os.O_RDONLY | NOFOLLOW | os.O_DIRECTORY
CHUNK = 1024 * 1024
MAX_CONTAINER = 1024 ** 3
MAX_DECODED = 2 * MAX_CONTAINER
MAX_MEMBERS = 65536


class Refused(ValueError):
    """The operation requires a corrected mapping or an explicit review."""


def need(condition, message):
    if not condition:
        raise Refused(message)


def strict_json(data):
    def pairs(items):
        result = {}
        for key, value in items:
            need(key not in result, "duplicate JSON key")
            result[key] = value
        return result

    return json.loads(data, object_pairs_hook=pairs)


def hex_id(value, digits):
    return isinstance(value, str) and re.fullmatch(rf"[0-9a-f]{{{digits}}}", value)


def parts(path):
    need(isinstance(path, str) and "\\" not in path and "\x00" not in path, "unsafe path")
    names = path.split("/")
    need(all(name not in {"", ".", ".."} for name in names), "unsafe path")
    return names


def absolute(path):
    need(isinstance(path, str) and path.startswith("/"), "absolute canonical path required")
    parts(path[1:])
    return PurePosixPath(path)


@contextmanager
def directory(path):
    # Traverse from / with O_NOFOLLOW on every component. Operators supply canonical paths.
    path = absolute(str(path))
    fd = os.open("/", DIRECTORY)
    try:
        for name in path.parts[1:]:
            next_fd = os.open(name, DIRECTORY, dir_fd=fd)
            os.close(fd)
            fd = next_fd
        yield fd
    finally:
        os.close(fd)


@contextmanager
def mapped_file(root_fd, relative, device):
    names = parts(relative)
    parent = os.dup(root_fd)
    try:
        for name in names[:-1]:
            child = os.open(name, DIRECTORY, dir_fd=parent)
            os.close(parent)
            parent = child
            need(os.fstat(parent).st_dev == device, "mapping crosses a mount boundary")
        fd = os.open(names[-1], os.O_RDONLY | NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(stream.fileno())
            need(stat.S_ISREG(info.st_mode) and info.st_dev == device, "expected regular file on selected volume")
            yield stream, info
    finally:
        os.close(parent)


def snapshot(info):
    return {
        "device": info.st_dev, "inode": info.st_ino, "bytes": info.st_size,
        "mtime_ns": info.st_mtime_ns, "ctime_ns": info.st_ctime_ns,
    }


def digest_stream(stream, limit=None):
    total = 0
    digest = hashlib.sha256()
    while block := stream.read(CHUNK):
        total += len(block)
        need(limit is None or total <= limit, "member read exceeds bound")
        digest.update(block)
    return total, digest.hexdigest()


class BoundedReader:
    def __init__(self, stream):
        self.stream = stream
        self.consumed = 0

    def read(self, size):
        # A decompressor may expand metadata before tarfile exposes a member.
        need(size >= 0 and self.consumed + size <= MAX_DECODED, "decoded archive exceeds bound")
        data = self.stream.read(size)
        self.consumed += len(data)
        return data


def inspect_members(stream, kind, requested, size):
    need(size <= MAX_CONTAINER, "container exceeds inspection bound")
    stream.seek(0)
    seen = set()
    observations = []
    expanded = 0

    def check_member(name, regular, is_dir, length, open_body):
        nonlocal expanded
        raw_name = name
        name = name.rstrip("/") if is_dir else name
        # Tar commonly prefixes every member with './' and adds a root directory.
        # Canonicalize only that single prefix, then apply the usual path and
        # duplicate checks. ZIP paths retain the original strict policy.
        if kind in {"tar", "tar.gz"} and name == "." and is_dir:
            need(length == 0, "tar root directory has data")
            need(name not in seen and len(seen) < MAX_MEMBERS, "duplicate members or member count exceeds bound")
            seen.add(name)
            return
        if kind in {"tar", "tar.gz"} and name.startswith("./"):
            name = name[2:]
        parts(name)
        need(name not in seen and len(seen) < MAX_MEMBERS, "duplicate members or member count exceeds bound")
        need(is_dir or regular, "non-regular archive member")
        need(0 <= length <= MAX_DECODED - expanded, "archive member sizes exceed bound")
        expanded += length
        seen.add(name)
        if name not in requested:
            return
        need(regular, "requested provenance member is not a regular file")
        with open_body() as body:
            count, sha = digest_stream(body, length)
        need(count == length, "provenance member size mismatch")
        expected = requested[name]
        observations.append({
            "name": name, "raw_name": raw_name, "bytes": count, "sha256": sha,
            "state": "OBSERVED" if expected is None else "MATCH" if expected == sha else "MISMATCH",
        })

    if kind == "zip":
        with zipfile.ZipFile(stream) as archive:
            for item in archive.infolist():
                mode = stat.S_IFMT(item.external_attr >> 16)
                need(item.orig_filename == item.filename and not item.flag_bits & 1, "invalid or encrypted ZIP member")
                need(mode in {0, stat.S_IFREG, stat.S_IFDIR}, "special ZIP member")
                check_member(item.filename, not item.is_dir() and mode in {0, stat.S_IFREG},
                             item.is_dir(), item.file_size, lambda: archive.open(item))
    else:
        def read_tar(body):
            with tarfile.open(fileobj=BoundedReader(body), mode="r|") as archive:
                for item in archive:
                    need(item.sparse is None, "sparse tar member")
                    check_member(item.name, item.isfile(), item.isdir(),
                                 item.size, lambda: archive.extractfile(item))

        if kind == "tar.gz":
            with gzip.GzipFile(fileobj=stream) as body:
                read_tar(body)
        else:
            read_tar(stream)
    observations.extend({"name": name, "state": "MISSING"} for name in sorted(requested.keys() - seen))
    status = "REVIEW" if any(x["state"] in {"MISMATCH", "MISSING"} for x in observations) else "INSPECTED"
    return {"state": status, "count": len(seen), "provenance": observations}


def check_binding(row, binding, root):
    location = absolute(root["path"])
    relative = binding["path"]
    result = {
        "record_id": row["id"], "root_id": binding["root_id"], "path": relative,
        "artifact_kind": row["artifact_kind"], "historical_disposition": row["qualification"],
        "candidate": row["candidate"], "related_identities": row["related_identities"],
        "sources": row["sources"], "raw_evidence": row["raw_evidence"],
        "ci": binding.get("ci"), "expected_bytes": row["expected_size_bytes"],
        "expected_sha256": row["expected_sha256"], "observed_bytes": None,
        "observed_sha256": None, "before": None, "after": None,
        "members": {"state": "NOT_INSPECTED"}, "byte_comparison": "UNAVAILABLE",
        "decision": "UNAVAILABLE", "error": None,
    }
    root_checked = False
    try:
        with directory(location) as root_fd:
            initial_root = os.fstat(root_fd)
            need(initial_root.st_dev == root["device"], "approved root device changed")
            root_checked = True
            with mapped_file(root_fd, relative, initial_root.st_dev) as (stream, first):
                result["before"] = snapshot(first)
                limit = binding.get("max_bytes")
                need(limit is None or first.st_size <= limit, "file exceeds operator-authorized byte budget")
                count, sha = digest_stream(stream, limit)
                result["observed_bytes"], result["observed_sha256"] = count, sha
                expected_bytes, expected_sha = result["expected_bytes"], result["expected_sha256"]
                if (expected_bytes is not None and count != expected_bytes) or (expected_sha and sha != expected_sha):
                    result["decision"] = result["byte_comparison"] = "MISMATCH"
                elif expected_sha is None:
                    result["decision"] = result["byte_comparison"] = "OBSERVED_UNBOUND"
                else:
                    result["decision"] = result["byte_comparison"] = "MATCH"
                    kind = binding.get("format")
                    if kind:
                        result["members"] = inspect_members(stream, kind, binding.get("members", {}), count)
                        if result["members"]["state"] == "REVIEW":
                            result["decision"] = "UNAVAILABLE"
                            result["error"] = "requested provenance member missing or mismatched"
                    else:
                        result["members"] = {"state": "NOT_APPLICABLE"}
                result["after"] = snapshot(os.fstat(stream.fileno()))
                need(count == first.st_size and result["before"] == result["after"], "opened file changed")
            # Reopen by name to reject a replacement path or a swapped mount.
            with directory(location) as final_root_fd:
                final_root = os.fstat(final_root_fd)
                need((initial_root.st_dev, initial_root.st_ino) == (final_root.st_dev, final_root.st_ino),
                     "approved root changed")
                with mapped_file(final_root_fd, relative, initial_root.st_dev) as (_, current):
                    need(snapshot(current) == result["after"], "mapped path changed")
    except FileNotFoundError as error:
        result.update(decision="MISSING" if root_checked and result["before"] is None else "UNAVAILABLE",
                      error=str(error))
    except (OSError, EOFError, ValueError, tarfile.TarError, zipfile.BadZipFile, RuntimeError) as error:
        result.update(decision="UNAVAILABLE", error=str(error))
    return result


def checked_ci(row, binding, data):
    if row["artifact_kind"] != "git_actions_artifact":
        # Private runner logs can point to an existing CI attempt via related_records.
        advertised = [record["ci"] for record in data["records"]
                      if record["id"] in row["related_records"] and record["artifact_kind"] == "git_actions_run"]
    else:
        advertised = [record["ci"] for record in data["records"]
                      if record["artifact_kind"] == "git_actions_run" and row["id"] in record["related_records"]]
    ci = binding.get("ci")
    if not advertised:
        need(ci is None and row["artifact_kind"] != "git_actions_artifact", "CI mapping has no known inventory attempt")
        return
    need(isinstance(ci, dict), "CI file needs run, attempt and job or artifact identity")
    matched = [item for item in advertised if (item["run_id"], item["attempt"]) == (ci.get("run_id"), ci.get("attempt"))]
    need(len(matched) == 1, "CI attempt differs from inventory")
    if row["artifact_kind"] == "git_actions_artifact":
        need(set(ci) == {"run_id", "attempt", "artifact_id"}
             and row["id"].endswith("-" + str(ci["artifact_id"])), "CI artifact ID differs from inventory")
    else:
        need(set(ci) == {"run_id", "attempt", "job_id"}
             and ci["job_id"] in {job["id"] for job in matched[0]["jobs"]}, "CI job ID differs from inventory")


def validate_plan(plan, inventory):
    required = {"schema", "operator_confirmed", "admission", "inventory_sha256",
                "roots", "requested_ids", "bindings"}
    need(required <= plan.keys() <= required | {"record_decisions"}, "unexpected plan fields")
    need(plan["schema"] == "rc1-t02-plan-v1" and plan["operator_confirmed"] is True,
         "operator confirmation is required")
    admission = plan["admission"]
    need(set(admission) == {"commit", "tree", "receipt"} and hex_id(admission["commit"], 40)
         and hex_id(admission["tree"], 40) and isinstance(admission["receipt"], str)
         and REVIEW_RECEIPT.fullmatch(admission["receipt"]), "exact T01 admission receipt required")
    need(hex_id(plan["inventory_sha256"], 64), "expected inventory SHA-256 required")
    roots = plan["roots"]
    need(set(roots) <= set(inventory["t02"]["root_ids"]), "unknown root ID")
    for root in roots.values():
        need(set(root) == {"path", "device", "volume_id"} and type(root["device"]) is int and root["device"] >= 0
             and isinstance(root["volume_id"], str) and root["volume_id"].strip(), "explicit confirmed root required")
        absolute(root["path"])
    rows = {r["id"]: r for r in inventory["records"] if r["artifact_kind"] in BYTE_KINDS}
    requested = plan["requested_ids"]
    need(isinstance(requested, list) and requested and len(requested) == len(set(requested))
         and set(requested) <= rows.keys(), "requested IDs must identify distinct lookup records")
    decisions = plan.get("record_decisions", {})
    need(isinstance(decisions, dict) and decisions.keys() <= set(requested), "decision uses unrequested record")
    for item in decisions.values():
        need(set(item) == {"decision", "reason", "locator"}
             and item["decision"] in {"UNAVAILABLE", "NOT_APPLICABLE"}
             and all(isinstance(item[k], str) and item[k].strip() for k in ("reason", "locator")),
             "explicit decision needs a reason and receipt locator")
        if item["decision"] == "NOT_APPLICABLE":
            need(REVIEW_RECEIPT.fullmatch(item["locator"]), "NOT_APPLICABLE needs an independent review receipt")
    paths = set()
    for binding in plan["bindings"]:
        need({"record_id", "root_id", "path"} <= set(binding) <= {
            "record_id", "root_id", "path", "rename_reason", "format", "members", "ci", "max_bytes"
        }, "unexpected mapping fields")
        row_id, root_id, relative = (binding[f] for f in ("record_id", "root_id", "path"))
        need(row_id in requested and root_id in roots, "mapping uses unrequested record or unconfirmed root")
        need(row_id not in decisions, "record cannot have a mapping and an explicit no-path decision")
        basename = parts(relative)[-1]
        key = (root_id, relative)
        need(key not in paths, "path is attributed more than once")
        paths.add(key)
        row = rows[row_id]
        original = row["filename"]
        if original and basename not in {original, *row["alias_filenames"]}:
            need(isinstance(binding.get("rename_reason"), str) and binding["rename_reason"].strip(), "renamed file needs provenance")
        kind = binding.get("format")
        need(kind is None or kind in FORMATS, "unrecognized archive format")
        limit = binding.get("max_bytes")
        need(limit is None or (type(limit) is int and limit > 0), "invalid operator byte budget")
        if row["artifact_kind"] in ARCHIVE_KINDS:
            need(kind in FORMATS, "archive mapping requires the declared container format")
        members = binding.get("members", {})
        need(isinstance(members, dict) and bool(members) == bool(kind),
             "archive mappings require named provenance members")
        for name, sha in members.items():
            parts(name)
            need(sha is None or hex_id(sha, 64), "invalid provenance-member digest")
        checked_ci(row, binding, inventory)
    return rows


def collect(plan, rows):
    items = [check_binding(rows[b["record_id"]], b, plan["roots"][b["root_id"]])
             for b in plan["bindings"]]
    by_inode = {}
    for item in items:
        identity = item["before"]
        if identity:
            key = identity["device"], identity["inode"]
            by_inode.setdefault(key, []).append(item)
    for aliases in by_inode.values():
        if len({item["record_id"] for item in aliases}) > 1:
            for item in aliases:
                item.update(decision="AMBIGUOUS", error="same opened file claimed by multiple records")
    mapped = {item["record_id"] for item in items}
    for record_id in plan["requested_ids"]:
        if record_id not in mapped:
            row = rows[record_id]
            decision = plan.get("record_decisions", {}).get(record_id)
            items.append({
                "record_id": record_id, "historical_disposition": row["qualification"],
                "artifact_kind": row["artifact_kind"], "candidate": row["candidate"],
                "sources": row["sources"], "expected_bytes": row["expected_size_bytes"],
                "expected_sha256": row["expected_sha256"], "decision": decision["decision"] if decision else "MISSING",
                "decision_receipt": decision, "error": None if decision else "no operator-provided mapping",
            })
    return items


def bind_inventory(repo, plan):
    def git(*args):
        return subprocess.check_output(["git", "-C", str(repo), *args], stderr=subprocess.PIPE)

    admission = plan["admission"]
    # Validate tokens before constructing an object expression.
    commit = admission["commit"]
    need(hex_id(commit, 40) and hex_id(admission["tree"], 40), "invalid admission SHA/tree")
    tree = git("rev-parse", f"{commit}^{{tree}}").decode().strip()
    need(tree == admission["tree"], "admitted source tree differs")
    data = git("show", f"{commit}:{INVENTORY}")
    need(hashlib.sha256(data).hexdigest() == plan["inventory_sha256"], "inventory SHA-256 differs")
    inventory = strict_json(data)
    need(inventory["schema"] == "rc1-evidence-custody-v1", "unexpected inventory schema")
    return inventory


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk-git", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--private-ledger", required=True, help="new absolute output path outside evidence roots")
    args = parser.parse_args()
    plan = strict_json(args.plan.read_bytes())
    # Reject an unconfirmed plan before opening evidence roots.
    need(plan.get("operator_confirmed") is True, "operator confirmation is required")
    inventory = bind_inventory(args.sdk_git, plan)
    rows = validate_plan(plan, inventory)
    requested = sorted(plan["requested_ids"])
    unrequested = sorted(rows.keys() - set(requested))
    coverage = {
        "inventory_record_count": len(inventory["records"]),
        "lookup_record_count": len(rows),
        "requested_record_count": len(requested),
        "requested_ids": requested,
        "unrequested_record_count": len(unrequested),
        "unrequested_ids": unrequested,
    }
    output = absolute(args.private_ledger)
    need(all(absolute(root["path"]) not in output.parents for root in plan["roots"].values()),
         "ledger must be outside read-only evidence roots")
    with directory(output.parent) as parent:
        fd = os.open(output.name, os.O_CREAT | os.O_EXCL | os.O_WRONLY | NOFOLLOW, 0o600, dir_fd=parent)
        with os.fdopen(fd, "w", encoding="utf-8") as ledger:
            items = collect(plan, rows)
            data = {
                "schema": SCHEMA, "verifier_version": VERSION, "recorded_at_utc": datetime.now(timezone.utc).isoformat(),
                "admission": plan["admission"], "inventory_sha256": plan["inventory_sha256"],
                "operator_confirmed": True, "root_volume_ids": {k: v["volume_id"] for k, v in plan["roots"].items()},
                "requested_ids": plan["requested_ids"], "coverage": coverage, "results": items,
            }
            encoded = (json.dumps(data, indent=2, sort_keys=True) + "\n").encode()
            ledger.write(encoded.decode())
            ledger.flush()
            os.fsync(ledger.fileno())
    # Stdout carries only the redacted ledger. The private ledger stays on the operator's host.
    reviewer_fields = (
        "record_id", "artifact_kind", "historical_disposition", "decision", "byte_comparison",
        "expected_bytes", "observed_bytes", "expected_sha256", "observed_sha256", "ci",
    )
    counts = {decision: sum(item["decision"] == decision for item in items)
              for decision in sorted({item["decision"] for item in items})}
    print(json.dumps({
        "schema": SCHEMA, "verifier_version": VERSION, "admission": plan["admission"],
        "inventory_sha256": plan["inventory_sha256"], "coverage": coverage,
        "counts": counts, "ledger_bytes": len(encoded),
        "ledger_sha256": hashlib.sha256(encoded).hexdigest(),
        "results": [{key: item[key] for key in reviewer_fields if key in item}
                    | {"member_state": item.get("members", {}).get("state")} for item in items],
    }, indent=2, sort_keys=True))
    return 0 if all(item["decision"] in {"MATCH", "NOT_APPLICABLE"} for item in items) else 1


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        # Keep path-bearing exceptions out of the reviewer export.
        print(f"S01-T02 could not complete ({type(error).__name__})", file=sys.stderr)
        raise SystemExit(2) from None
