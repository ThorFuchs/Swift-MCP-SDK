#!/usr/bin/env python3
"""Validate the S01-T01 metadata register. This program never opens evidence files."""

import argparse
from collections import Counter, defaultdict
from copy import deepcopy
import json
from pathlib import Path
import re
import subprocess
from urllib.parse import urlparse


DIRECTORY = Path(__file__).resolve().parent
SDK = "ThorFuchs/Swift-MCP-SDK"
ROLES = {
    SDK: "sdk_control_tower",
    "ThorFuchs/Swift-MCP-Server": "core_donor",
    "ThorFuchs/Swift-MCP-Server-HTTP": "http_donor",
}
KINDS = {
    "historical_return_archive", "metadata_return", "git_bundle", "raw_log",
    "prepared_launcher", "diagnostic_record", "git_actions_run",
    "git_actions_artifact", "tracked_reference", "tracked_fixture",
    "tracked_notice", "tracked_contract", "future_expected_return", "missing_evidence",
}
BYTE_LOOKUP_KINDS = {
    "historical_return_archive", "metadata_return", "git_bundle", "raw_log",
    "prepared_launcher", "diagnostic_record", "git_actions_artifact", "missing_evidence",
}
RECORD_FIELDS = {
    "id", "repository", "repository_role", "gate", "artifact_kind", "qualification",
    "qualification_class", "scope", "candidate", "related_identities", "filename",
    "expected_size_bytes", "expected_sha256", "reported_malformed_digest",
    "expected_filename_pattern", "sources", "alias_filenames", "related_records",
    "raw_evidence", "local_custody", "unknown_metadata",
}
REQUIRED = {
    "core_foundation": "C-A12-STUDIO C-A14-STUDIO C-A15-STUDIO C-A16E H-B3 H-N44 H-A21-FULL",
    "core_a22a": "C-A22A-RED C-A22A-GREEN H-A22A",
    "core_a22b": (
        "C-A22B1-RED1 C-A22B1-RED2 C-A22B1-GREEN H-A22B1 C-A22B2-RED C-A22B2-GREEN H01 "
        "CI-C-46083838703-A1 CI-C-46085239421-A1 CI-C-46193913838-A1 CI-C-46193913838-A2 "
        "C-A22B3-RED1 C-A22B3-RED2 C-A22B3A C-A22B3B-GREEN1 C01 C-GAP-TEARDOWN "
        "C-GAP-COMBINED C-GAP-BOUNDS C-GAP-HTTP-LIFECYCLE"
    ),
    "core_a22c": (
        "C-MRTR-RED C-MRTR-GREEN C-ENVELOPE-RED C-ENVELOPE-GREEN C-BATCH-RED C-BATCH-GREEN "
        "C-CANCEL-RED C-CANCEL-GREEN C-SAMPLING-RED1 C02 C-L-POWER-DRAFT C-L-POWER-FINAL "
        "C-GAP-SAMPLING C-GAP-AUTHORITY"
    ),
    "core_a22d": (
        "C-D11 C-D12-RED C-D12-FOCUSED C03 H-D12-E H-D12-E1 H-D12-E2 H-D12-E3 H-D12-E31 "
        "H-D12-E32 H-GAP-D12-E33 CI-C-46166740638-A1 C-GAP-D12-CI C-GAP-D12-OPT "
        "C-GAP-D2 C-GAP-D3 C-GAP-D4 C-GAP-D5 C-GAP-D6"
    ),
    "core_a23_release": (
        "C-CONSUMER-RED1 C-CONSUMER-RED2 C-TASKS-GREEN1 C04 C-BOUNDARY-RED3 "
        "C-FRONTMATTER-GREEN3A C-TASKS-GREEN3B C05 C-GAP-GREEN3C C-GAP-RELEASE"
    ),
    "http_h1_h2": "H-H1-ORIGIN H02 CI-H-45604079743-A1 CI-H-45628707858-A1 CI-H-46515207746-A1 H-GAP-H14",
    "http_h3_h4_h5": "H-GAP-H3 H-GAP-H4-COOP H-GAP-H4-NIO H-GAP-H52 H-GAP-H53 H-GAP-H54 H-H5-REPLAY H-GAP-RELEASE",
    "http_graph": "H03 H04 H05 H-L-G11R2 H-GAP-G11R2 H-GAP-G12",
    "sdk_u00_u01_u02": "S-GIT-RETURN S-GIT-BUNDLE-C S-GIT-BUNDLE-H S-GAP-RAW S-GAP-ADMISSION S-U01-SCAFFOLD S-GAP-U01 S-R1-RETURN S-R2-RETURN S-GAP-FLOOR",
    "reference_fixture_attribution": "C-REFERENCE C-STDIO-FIXTURE H-FIXTURE H-FIXTURE-B3 H-REFEREE-PUBLISHED C-NOTICE H-NOTICE S-LICENSE-CONSERVATION",
}
EXCLUSIONS = {"EX-UNREACHABLE", "EX-LFS", "EX-GITLINK", "EX-LOCAL", "EX-GITHUB", "EX-NATIVE-INPUTS", "EX-REDUNDANCY"}
REVIEWED_DISPOSITIONS = {
    "C02": "RED_CONFIRMED",
    "C05": "HOLD_INFRASTRUCTURE",
    "H01": "PASS_SCOPED",
    "H03": "RESOLUTION_ONLY",
    "H04": "BUILD_BLOCKED",
    "H05": "HOLD_HARNESS",
    "H-D12-E31": "HOLD_INFRASTRUCTURE",
    "H-D12-E32": "HOLD_HARNESS",
    "H-GAP-D12-E33": "NOT_RUN",
    "CI-C-46193913838-A1": "CI_FAILURE",
    "CI-C-46193913838-A2": "CI_SUCCESS",
    "CI-H-46515207746-A1": "DIAGNOSTIC_CI_PASS",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def object_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"duplicate JSON field {key}")
        result[key] = value
    return result


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=object_pairs)


def keys(value, required, optional=()):
    require(isinstance(value, dict), "expected an object")
    missing = set(required) - value.keys()
    extra = value.keys() - set(required) - set(optional)
    require(not missing and not extra, f"missing fields {sorted(missing)}, unknown fields {sorted(extra)}")


def digest(value, digits):
    return isinstance(value, str) and re.fullmatch(rf"[0-9a-f]{{{digits}}}", value) is not None


def nonempty(value):
    return isinstance(value, str) and bool(value.strip())


def basename(value):
    return (nonempty(value) and value not in {".", ".."}
            and not any(c in value for c in "/\\*?[]\0\n\r"))


def evidence_url(value):
    parsed = urlparse(value)
    require(parsed.scheme == "https" and parsed.netloc in {"github.com", "api.github.com"}
            and not parsed.query, f"invalid evidence link {value}")
    parts = parsed.path.strip("/").split("/")
    if parsed.netloc == "api.github.com":
        require(parts[0] == "repos", f"invalid GitHub API evidence link {value}")
        parts = parts[1:]
    require("/".join(parts[:2]) in ROLES and len(parts) >= 4, f"unscoped evidence link {value}")
    route = parts[2]
    require(route in {"blob", "tree", "commit", "issues", "pull", "actions"}, f"wrong evidence route {value}")
    if route in {"blob", "tree", "commit"}:
        require(digest(parts[3], 40), f"moving or invalid Git reference {value}")
        require(len(parts) > 4 or route == "commit", f"missing pinned path {value}")
    elif route in {"issues", "pull"}:
        require(parts[3].isdigit() and (not parsed.fragment or re.fullmatch(
            r"(issuecomment|discussion_r|pullrequestreview)[-_]?\d+", parsed.fragment
        )), f"invalid issue or PR locator {value}")
    else:
        require(parts[3] in {"runs", "artifacts"} and len(parts) > 4 and parts[4].isdigit(),
                f"unlocatable Actions evidence {value}")
    return parts


def validate(data, seed):
    keys(data, {"schema", "task", "authority", "date", "execution_class", "status", "sdk_base",
                "seed_revision", "branch", "t02", "branches", "github_review", "coverage", "exclusions", "records"})
    require(data["schema"] == "rc1-evidence-custody-v1" and data["task"] == "S01-T01", "wrong schema or task")
    require(data["authority"] == seed["issue"] and data["branch"] == "work/s01-t01-evidence-custody",
            "authority or branch mismatch")
    require(data["execution_class"] == ["CODEX_READY", "REVIEW_REQUIRED"]
            and data["status"] == "PREPARED_FOR_REVIEW", "invalid review status")
    keys(data["t02"], {"execution_class", "entry", "root_ids", "root_paths", "handoff"})
    require(data["t02"]["execution_class"] == "OPERATOR_REQUIRED" and data["t02"]["root_paths"] is None,
            "T02 root selection is reserved for the operator")
    require(len(data["t02"]["root_ids"]) == len(set(data["t02"]["root_ids"])), "duplicate operator root IDs")

    trees = {}
    pinned_paths = set()

    def identity(item):
        keys(item, {"repository", "role", "commit", "tree", "identity_note"})
        repo, commit, tree = item["repository"], item["commit"], item["tree"]
        require(repo in ROLES and nonempty(item["role"]), "invalid source repository or role")
        require(commit is None or digest(commit, 40), f"invalid commit {commit}")
        require(tree is None or (commit is not None and digest(tree, 40)), f"invalid tree {tree}")
        require(tree is not None or nonempty(item["identity_note"]), "missing identity without a reason")
        if tree:
            require(trees.setdefault((repo, commit), tree) == tree, f"conflicting tree for {repo}@{commit}")

    for key in ("sdk_base", "seed_revision"):
        identity(data[key])
        require(data[key]["repository"] == SDK, "SDK anchor has wrong repository")
    require(data["sdk_base"]["commit"] == seed["source_baseline"], "wrong accepted base")
    require(set(data["branches"]) == set(data["github_review"]) == set(ROLES), "incomplete repository discovery")
    for repo in ROLES:
        names = set()
        for row in data["branches"][repo]:
            keys(row, {"branch", "commit", "tree", "ahead_of_main", "behind_main", "paths_changed_since_merge_base"})
            require(nonempty(row["branch"]) and row["branch"] not in names, "duplicate branch")
            names.add(row["branch"])
            require(all(type(row[k]) is int and row[k] >= 0 for k in (
                "ahead_of_main", "behind_main", "paths_changed_since_merge_base")), "invalid branch comparison")
            identity({"repository": repo, "role": "advertised_head", "commit": row["commit"],
                      "tree": row["tree"], "identity_note": None})
        require("main" in names, "missing main branch")
        review = data["github_review"][repo]
        keys(review, {"examined_search_results", "open_numbers", "open_issues", "pinned_prs"})
        for issue in review["open_issues"]:
            keys(issue, {"number", "url", "title"})
            require(evidence_url(issue["url"])[2:] == ["issues", str(issue["number"])], "issue identity mismatch")
        pr_ids = set()
        for pull in review["pinned_prs"]:
            keys(pull, {"number", "url", "title", "draft", "merged", "head", "base_commit", "merge_commit"})
            parts = evidence_url(pull["url"])
            require("/".join(parts[:2]) == repo and parts[2:] == ["pull", str(pull["number"])],
                    "PR link identity mismatch")
            require(pull["number"] not in pr_ids and digest(pull["base_commit"], 40), "invalid PR identity")
            require(pull["merge_commit"] is None or digest(pull["merge_commit"], 40), "invalid PR merge commit")
            pr_ids.add(pull["number"])
            identity(pull["head"])
            require(pull["head"]["repository"] == repo, "PR head repository mismatch")
        require(set(review["open_numbers"]) <= pr_ids, "open PR has no pinned review")

    rows = {}
    hashes = {}
    names = defaultdict(list)
    attempts = set()
    for row in data["records"]:
        key = row["id"]
        kind = row["artifact_kind"]
        keys(row, RECORD_FIELDS, {"ci"} if kind == "git_actions_run" else ())
        require(re.fullmatch(r"[A-Z][A-Z0-9-]+", key) and key not in rows, f"duplicate or invalid ID {key}")
        rows[key] = row
        repo = row["repository"]
        require(ROLES.get(repo) == row["repository_role"] and kind in KINDS, f"invalid role or kind in {key}")
        require(all(nonempty(row[k]) for k in ("gate", "scope", "qualification", "raw_evidence")), f"missing scope in {key}")
        require(row["local_custody"] == ("NOT_VERIFIED" if kind in BYTE_LOOKUP_KINDS else "NOT_APPLICABLE"),
                f"unsupported T01 custody claim in {key}")
        identity(row["candidate"])
        require(row["candidate"]["repository"] == repo, f"candidate belongs to wrong repository in {key}")
        for item in row["related_identities"]:
            identity(item)
        name, size, sha = (row[k] for k in ("filename", "expected_size_bytes", "expected_sha256"))
        require(name is None or basename(name), f"unsafe basename in {key}")
        require(size is None or (type(size) is int and size >= 0), f"invalid byte count in {key}")
        require(sha is None or digest(sha, 64), f"invalid SHA-256 in {key}")
        require(row["reported_malformed_digest"] is None or (
            nonempty(row["reported_malformed_digest"]) and not digest(row["reported_malformed_digest"], 64)
        ), f"malformed-digest field abused in {key}")
        require(row["expected_filename_pattern"] is None or (kind == "future_expected_return" and name is None),
                f"future pattern treated as original filename in {key}")
        missing = {k for k in ("filename", "expected_size_bytes", "expected_sha256") if row[k] is None}
        require(set(row["unknown_metadata"]) == missing and all(map(nonempty, row["unknown_metadata"].values())),
                f"missing or spurious unknown metadata in {key}")
        aliases = row["alias_filenames"]
        require(len(aliases) == len(set(aliases)) and name not in aliases and all(map(basename, aliases))
                and (not aliases or (sha is not None and len(row["sources"]) > 1)), f"unverified alias in {key}")
        if sha:
            require(sha not in hashes, f"duplicate artifact digest in {key} and {hashes.get(sha)}")
            hashes[sha] = key
        for filename in [name, *aliases]:
            if filename and kind in BYTE_LOOKUP_KINDS and kind != "git_actions_artifact":
                names[filename].append(row)
        require(bool(row["sources"]), f"no provenance for {key}")
        for source in row["sources"]:
            keys(source, {"url", "locator", "kind"}, {"git_object"})
            parts = evidence_url(source["url"])
            require(nonempty(source["locator"]), f"empty evidence locator in {key}")
            if parts[2] in {"blob", "tree"}:
                pinned_paths.add(("/".join(parts[:2]), parts[3], "/".join(parts[4:]), source.get("git_object")))
            require("git_object" not in source or digest(source["git_object"], 40), f"invalid Git object in {key}")
        if kind == "git_actions_run":
            ci = row["ci"]
            keys(ci, {"run_id", "attempt", "event", "jobs", "jobs_observed", "artifact_metadata_observed",
                      "listed_artifact_count", "raw_logs"})
            pair = (repo, ci["run_id"], ci["attempt"])
            require(pair not in attempts and type(ci["run_id"]) is int and ci["run_id"] > 0
                    and type(ci["attempt"]) is int and ci["attempt"] >= 1, "duplicate or invalid CI attempt")
            attempts.add(pair)
            require(evidence_url(row["sources"][0]["url"])[3:] == [
                "runs", str(ci["run_id"]), "attempts", str(ci["attempt"])], f"attempt locator mismatch in {key}")
            require(type(ci["jobs_observed"]) is bool and type(ci["artifact_metadata_observed"]) is bool,
                    f"invalid Actions metadata flags in {key}")
            count = ci["listed_artifact_count"]
            require((type(count) is int and count >= 0) if ci["artifact_metadata_observed"] else count is None,
                    f"invalid Actions artifact count in {key}")
            for job in ci["jobs"]:
                keys(job, {"name", "id", "url", "conclusion"})
                require(evidence_url(job["url"])[3:] == [
                    "runs", str(ci["run_id"]), "job", str(job["id"])], f"job locator mismatch in {key}")
    for name, candidates in names.items():
        if len(candidates) > 1:
            declared_hashes = {r["expected_sha256"] for r in candidates}
            require(None not in declared_hashes and len(declared_hashes) == len(candidates),
                    f"ambiguous repeated basename {name}")
    for key, row in rows.items():
        related = row["related_records"]
        require(len(related) == len(set(related)) and set(related) <= rows.keys() and key not in related,
                f"unresolved record reference in {key}")
    for original in seed["records"]:
        row = rows[original["id"]]
        for field in ("repository", "filename", "expected_size_bytes", "expected_sha256", "reported_malformed_digest"):
            require(original[field] is None or original[field] == row[field], f"lost seed value {row['id']} {field}")
        require(original["commit"] is None or original["commit"] == row["candidate"]["commit"], "lost seed candidate")
        require(original["tree"] is None or original["tree"] == row["candidate"]["tree"], "lost seed tree")
        require(original["source"] in {s["url"] for s in row["sources"]}, "lost original receipt locator")
    c02 = rows["C02"]
    require(c02["expected_sha256"] == "c076bdaa54f749f3dd3d83c4089e167cbea4f8a5d7df726ee9d1a7b0df2ab933"
            and len(c02["reported_malformed_digest"]) == 61, "lost original or reconciled C02 digest")
    for row_id, disposition in REVIEWED_DISPOSITIONS.items():
        require(rows[row_id]["qualification"] == disposition, f"historic disposition changed in {row_id}")
    require(set(data["coverage"]) == set(REQUIRED), "missing or unknown gate group")
    for group, mandatory in REQUIRED.items():
        ids = data["coverage"][group]
        require(len(ids) == len(set(ids)) and set(mandatory.split()) <= set(ids) <= rows.keys(),
                f"incomplete coverage for {group}")
    exclusions = data["exclusions"]
    require({x["id"] for x in exclusions} == EXCLUSIONS and len(exclusions) == len(EXCLUSIONS),
            "missing or duplicate custody exclusion")
    for item in exclusions:
        keys(item, {"id", "scope", "source"})
        require(nonempty(item["scope"]), "empty custody exclusion")
        evidence_url(item["source"])
    return trees, pinned_paths


def verify_git(trees, pinned_paths, checkouts):
    """Check committed source data without fetching or touching private evidence."""
    def git(repo, *args):
        path = checkouts[repo]
        result = subprocess.run(["git", "-C", str(path), *args], check=True,
                                capture_output=True, text=True)
        return result.stdout.strip()

    for (repo, commit), tree in sorted(trees.items()):
        require(git(repo, "rev-parse", f"{commit}^{{tree}}") == tree, f"Git tree mismatch for {repo}@{commit}")
    for repo, commit, path, expected in sorted(pinned_paths, key=lambda x: (*x[:3], x[3] or "")):
        actual = git(repo, "rev-parse", f"{commit}:{path}")
        require(expected is None or actual == expected, f"Git object mismatch for {repo}@{commit}:{path}")
    return len(trees), len(pinned_paths)


def controls(data, seed):
    def reject(label, mutation):
        copy = deepcopy(data)
        mutation(copy)
        try:
            validate(copy, seed)
        except (ValueError, KeyError) as error:
            print(f"PASS {label}: {error}")
        else:
            raise ValueError(f"{label} failed to reject invalid data")

    reject("duplicate record ID", lambda x: x["records"].append(x["records"][0]))
    reject("unknown field", lambda x: x["records"][0].update(sha265="typo"))
    reject("floating-point byte count", lambda x: x["records"][0].update(expected_size_bytes=78.0))
    reject("truncated hash", lambda x: x["records"][0].update(expected_sha256="b" * 61))
    reject("moving provenance", lambda x: x["records"][0]["sources"].append({
        "url": f"https://github.com/{SDK}/blob/main/README.md", "kind": "pinned_git_path", "locator": "README",
    }))
    reject("unexplained missing tree", lambda x: x["records"][0]["candidate"].update(tree=None))
    reject("mismatched repository", lambda x: x["records"][0]["candidate"].update(repository=SDK))
    reject("unverified alias", lambda x: x["records"][0].update(alias_filenames=["another.tar.gz"]))
    reject("duplicate byte identity", lambda x: x["records"][1].update(expected_sha256=x["records"][0]["expected_sha256"]))
    reject("ambiguous basename", lambda x: next(r for r in x["records"] if r["id"] == "H-H1-ORIGIN")
           .update(filename=x["records"][0]["filename"]))
    reject("missing required gate", lambda x: x["coverage"]["http_graph"].remove("H-GAP-G11R2"))
    reject("missing exclusion", lambda x: x["exclusions"].pop())
    reject("unverified custody promoted", lambda x: x["records"][0].update(local_custody="MATCH"))
    reject("infrastructure HOLD promoted", lambda x: next(r for r in x["records"] if r["id"] == "C05")
           .update(qualification="PASS_SCOPED"))
    try:
        json.loads('{"id":"a","id":"b"}', object_pairs_hook=object_pairs)
    except ValueError:
        print("PASS duplicate JSON field")
    else:
        raise ValueError("duplicate JSON field was accepted")


def operator_list(data):
    fields = ("id", "repository", "gate", "artifact_kind", "qualification", "filename",
              "expected_size_bytes", "expected_sha256", "alias_filenames", "raw_evidence",
              "unknown_metadata", "candidate", "related_identities", "sources")
    return [{field: row[field] for field in fields} for row in data["records"]
            if row["artifact_kind"] in BYTE_LOOKUP_KINDS]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", type=Path, default=DIRECTORY / "evidence-custody-inventory.json")
    parser.add_argument("--git-core", type=Path, help="read-only Core Git checkout or bare object store")
    parser.add_argument("--git-http", type=Path, help="read-only HTTP Git checkout or bare object store")
    parser.add_argument("--git-sdk", type=Path, default=DIRECTORY.parents[2])
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--self-test", action="store_true", help="run deliberate rejection controls")
    modes.add_argument("--operator-list", action="store_true", help="emit private-evidence lookup metadata as JSON")
    args = parser.parse_args()
    require(bool(args.git_core) == bool(args.git_http), "supply both donor Git stores for object validation")
    seed = read_json(DIRECTORY / "EVIDENCE-CUSTODY-SEED.json")
    data = read_json(args.inventory)
    trees, paths = validate(data, seed)
    if args.operator_list:
        print(json.dumps(operator_list(data), indent=2, ensure_ascii=False))
        return
    print(f"PASS static structure and provenance: {len(data['records'])} records, "
          f"{len(data['coverage'])} coverage groups, {len(data['exclusions'])} exclusions")
    counts = Counter(row["artifact_kind"] for row in data["records"])
    print("Record kinds: " + ", ".join(f"{key}={value}" for key, value in sorted(counts.items())))
    if args.git_core and args.git_http:
        n, m = verify_git(trees, paths, {
            SDK: args.git_sdk,
            "ThorFuchs/Swift-MCP-Server": args.git_core,
            "ThorFuchs/Swift-MCP-Server-HTTP": args.git_http,
        })
        print(f"PASS Git object identity: {n} distinct repository/commit/tree pairs and {m} pinned Git path locators")
    if args.self_test:
        controls(data, seed)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"FAIL: {error}") from None
