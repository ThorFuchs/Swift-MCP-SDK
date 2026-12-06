#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""U00-B.1: read-only remote capture; private local bundles and independent restore."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import tarfile
import tempfile
import time


class Hold(RuntimeError):
    pass


def require(ok, message):
    if not ok:
        raise Hold(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def file_digest(path):
    h = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def sha(value):
    require(isinstance(value, str) and re.fullmatch(r"[0-9a-f]{40}", value), "invalid Git SHA-1")
    return value


class Git:
    def __init__(self, logs):
        self.logs = logs
        self.records = []
        self.env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_NO_REPLACE_OBJECTS="1")
        for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY",
                    "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR", "GIT_NAMESPACE"):
            self.env.pop(key, None)

    def run(self, label, *args, cwd=None, allow=(0,), record=True):
        command = ["git", "-c", "core.hooksPath=/dev/null", "-c", "gc.auto=0",
                   "-c", "maintenance.auto=false", *map(str, args)]
        start = time.monotonic()
        try:
            p = subprocess.run(command, cwd=cwd, env=self.env, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, timeout=1800, check=False)
        except subprocess.TimeoutExpired as e:
            self.records.append({"stage": label, "timeout": True})
            (self.logs / f"{len(self.records):05d}.stderr").write_bytes(e.stderr or b"")
            raise Hold(f"{label}: command timeout") from e
        if record or p.returncode not in allow or p.stderr:
            self.records.append({"stage": label, "exit": p.returncode,
                                 "stdout_sha256": digest(p.stdout), "stderr_sha256": digest(p.stderr),
                                 "seconds": round(time.monotonic() - start, 3)})
            stem = self.logs / f"{len(self.records):05d}"
            if record:
                stem.with_suffix(".stdout").write_bytes(p.stdout)
            if p.stderr:
                stem.with_suffix(".stderr").write_bytes(p.stderr)
        require(p.returncode in allow, f"{label}: git exit {p.returncode}")
        return p.stdout, p.returncode


def refs_from_remote(raw):
    refs, sym, head = {}, None, None
    for line in raw.decode("utf-8").splitlines():
        value, name = line.split("\t", 1)
        if name == "HEAD":
            if value.startswith("ref: "):
                sym = value[5:]
            else:
                head = sha(value)
        elif not name.endswith("^{}"):
            require(name.startswith("refs/") and name not in refs, "unexpected remote ref")
            refs[name] = sha(value)
    require(bool(refs) and sym in refs and refs[sym] == head, "remote HEAD not captured")
    return {"head": sym, "head_sha": head, "refs": refs}


def local_refs(g, repo):
    raw = g.run("local_refs", "for-each-ref", "--format=%(objectname)%09%(refname)", cwd=repo)[0]
    result = {}
    for line in raw.decode("utf-8").splitlines():
        value, name = line.split("\t", 1)
        require(name not in result, "duplicate local ref")
        result[name] = sha(value)
    return result


def check_repo(g, repo, expected_refs, head):
    require(local_refs(g, repo) == expected_refs, "local ref population mismatch")
    require(g.run("head", "symbolic-ref", "HEAD", cwd=repo)[0].decode().strip() == head, "HEAD mismatch")
    require(g.run("object_format", "rev-parse", "--show-object-format", cwd=repo)[0].strip() == b"sha1", "unsupported object format")
    require(g.run("shallow", "rev-parse", "--is-shallow-repository", cwd=repo)[0].strip() == b"false", "shallow repository")
    require(not (repo / "objects/info/alternates").exists(), "alternate object store")
    require(not list((repo / "objects/pack").glob("*.promisor")), "promisor object store")
    g.run("fsck", "fsck", "--full", "--strict", cwd=repo)
    objects = g.run("reachable", "rev-list", "--objects", "--all", "--no-object-names", cwd=repo)[0]
    ids = sorted(set(objects.decode().splitlines()))
    require(bool(ids), "empty reachable object set")
    for value in ids:
        sha(value)
    return ids


def inventory_rows(g, repo, commit, expected):
    raw = g.run("ls_tree", "ls-tree", "-r", "-t", "-l", "-z", commit, cwd=repo)[0]
    rows = []
    for entry in raw.split(b"\0"):
        if not entry:
            continue
        meta, name = entry.split(b"\t", 1)
        mode, kind, oid, size = meta.decode().split()
        row = {"path": name.decode("utf-8"), "mode": mode, "type": kind, "sha": sha(oid)}
        if size != "-":
            row["size"] = int(size)
        rows.append(row)
    rows.sort(key=lambda x: x["path"])
    require(rows == sorted(expected, key=lambda x: x["path"]), "snapshot tree inventory mismatch")
    result, lfs, gitlinks = [], [], []
    for row in rows:
        if row["type"] == "commit":
            gitlinks.append(row["path"])
        if row["type"] != "blob":
            continue
        data = g.run("snapshot_blob", "cat-file", "blob", row["sha"], cwd=repo, record=False)[0]
        object_hash = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        require(len(data) == row["size"] and object_hash == row["sha"], "snapshot blob identity mismatch")
        result.append(dict(row, sha256=digest(data)))
        if data.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
            lfs.append(row["path"])
    return {"entries": len(rows), "blobs": result, "snapshot_lfs_pointers": lfs, "snapshot_gitlinks": gitlinks}


def reference_check(g, repo, inventory):
    blobs = {b["path"]: b for b in inventory["blobs"]}
    contract = blobs["Contracts/reference-manifest.json"]
    records = json.loads(g.run("reference_manifest", "cat-file", "blob", contract["sha"], cwd=repo)[0])["files"]
    paths = {r["path"] for r in records}
    require(len(records) == len(paths) == 194 and paths == {p for p in blobs if p.startswith("Reference/")}, "reference path set mismatch")
    for r in records:
        b = blobs[r["path"]]
        require((r["git_blob"], r["bytes"], r["sha256"]) == (b["sha"], b["size"], b["sha256"]), "reference digest mismatch")
    require(blobs["Sources/MCPProtocol/Resources/schema.json"]["sha256"] == blobs["Reference/Protocol/schema/2026-07-28/schema.json"]["sha256"], "bundled schema mismatch")
    return len(records)


def capture(g, role, url, donor, expected, anchors, custody, review):
    mirror, bundle, restored = (custody / f"{role}{suffix}" for suffix in (".git", ".bundle", ".restore.git"))
    before = refs_from_remote(g.run("remote_before", "ls-remote", "--symref", url)[0])
    write(review / f"{role}-remote-before.json", before)
    require(not any(n.startswith("refs/preservation/") for n in before["refs"]), "remote preservation namespace collision")
    g.run("mirror_clone", "clone", "--mirror", "--no-local", url, mirror)
    require(local_refs(g, mirror) == before["refs"], "remote refs changed during clone")
    for oid in sorted(set(anchors)):
        sha(oid)
        ref = "refs/preservation/anchors/" + oid
        _, code = g.run("anchor_probe", "cat-file", "-e", oid + "^{commit}", cwd=mirror, allow=(0, 1, 128))
        if code:
            # Exact historical object only; this writes solely to the private mirror.
            g.run("anchor_fetch", "fetch", "--no-tags", "--no-write-fetch-head", "origin", oid + ":" + ref, cwd=mirror)
        g.run("anchor_ref", "update-ref", ref, oid, cwd=mirror)
        require(g.run("anchor_type", "cat-file", "-t", oid, cwd=mirror)[0].strip() == b"commit", "anchor not a commit")
    after = refs_from_remote(g.run("remote_after", "ls-remote", "--symref", url)[0])
    write(review / f"{role}-remote-after.json", after)
    require(before == after, "remote refs moved during capture; preserve failed workspace and retry")
    expected_refs = dict(before["refs"], **{"refs/preservation/anchors/" + oid: oid for oid in anchors})
    objects = check_repo(g, mirror, expected_refs, before["head"])
    require(g.run("snapshot_tree", "rev-parse", donor["commit"] + "^{tree}", cwd=mirror)[0].decode().strip() == donor["tree"], "snapshot commit/tree mismatch")
    inventory = inventory_rows(g, mirror, donor["commit"], expected)
    reference_matches = reference_check(g, mirror, inventory) if role == "core" else None
    g.run("bundle_create", "bundle", "create", bundle, "--all", cwd=mirror)
    bundle_hash = file_digest(bundle)
    # Verification in an empty repository catches missing prerequisites.
    g.run("restore_init", "init", "--bare", restored)
    g.run("bundle_verify_empty", "bundle", "verify", bundle, cwd=restored)
    g.run("restore_fetch_bundle", "fetch", "--no-tags", bundle, "+refs/*:refs/*", cwd=restored)
    g.run("restore_head", "symbolic-ref", "HEAD", before["head"], cwd=restored)
    recovered = check_repo(g, restored, expected_refs, before["head"])
    require(objects == recovered, "restored reachable objects differ")
    require(g.run("restored_tree", "rev-parse", donor["commit"] + "^{tree}", cwd=restored)[0].decode().strip() == donor["tree"], "restored tree mismatch")
    require(inventory_rows(g, restored, donor["commit"], expected) == inventory, "restored snapshot bytes differ")
    require(file_digest(bundle) == bundle_hash, "bundle changed during restore")
    write(review / f"{role}-snapshot.json", inventory)
    write(review / f"{role}-refs.json", expected_refs)
    write(review / f"{role}-reachable.json", objects)
    return {"role": role, "commit": donor["commit"], "tree": donor["tree"],
            "remote_refs": len(before["refs"]), "anchors": len(set(anchors)),
            "reachable_objects": len(objects), "restored_objects": len(recovered),
            "tree_entries": inventory["entries"], "blob_count": len(inventory["blobs"]),
            "bundle": bundle.name, "bundle_bytes": bundle.stat().st_size, "bundle_sha256": bundle_hash,
            "reference_sha256_matches": reference_matches,
            "snapshot_lfs_pointers": inventory["snapshot_lfs_pointers"], "snapshot_gitlinks": inventory["snapshot_gitlinks"]}


def load_plan(source, review):
    def read(name):
        raw = (source / name).read_bytes()
        dest = review / "inputs" / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(raw)
        return json.loads(raw)
    inv = read("Docs/Migration/donor-inventory.json")
    overlays = read("Docs/Migration/Audit/branch-deltas.json")["overlays"]
    sources = read("Docs/Migration/Audit/ApplicationIntegration/source-register.json")["sources"]
    sources += read("Docs/Migration/Audit/ConsumerAPI/consumer-journeys.json")["additional_source_anchors"]
    plans = []
    repos = {"core": "ThorFuchs/Swift-MCP-Server", "http": "ThorFuchs/Swift-MCP-Server-HTTP"}
    require([d["role"] for d in inv["donors"]] == ["core", "http"], "unexpected donor set")
    for donor in inv["donors"]:
        role = donor["role"]
        require(donor["repo"] == repos[role], "unexpected donor repository")
        expected = read(f"Docs/Migration/Inventory/{role}-tree.json")
        require(expected["commit"] == donor["commit"] and expected["tree"] == donor["tree"], "inventory anchor mismatch")
        require(len(expected["entries"]) == donor["tree_entries"] and sum(x["type"] == "blob" for x in expected["entries"]) == donor["blob_entries"], "inventory count mismatch")
        anchors = {donor["commit"], *(b["sha"] for b in donor["branches"])}
        for o in overlays:
            if o["repository"] == donor["repo"]:
                anchors.update(o[k] for k in ("head", "comparison_base", "merge_base") if o.get(k))
        anchors.update(s["commit"] for s in sources if s["repository"] == donor["repo"])
        plans.append((role, "https://github.com/" + donor["repo"] + ".git", donor, expected["entries"], sorted(anchors)))
    require(sum(d[2]["blob_entries"] for d in plans) == 687, "unexpected baseline blob count")
    return plans


def run(source, expected_commit, output):
    require(output.is_absolute() and output.parent.is_dir(), "choose a new absolute output under an existing private volume")
    require(source not in output.resolve().parents and output.resolve() != source, "output must be outside source checkout")
    output.mkdir(mode=0o700, exist_ok=False)
    custody, review, logs = (output / name for name in ("custody", "review", "private-logs"))
    for p in (custody, review, logs):
        p.mkdir(mode=0o700)
    g = Git(logs)
    receipt = {"schema": 1, "gate": "U00-B.1", "status": "HOLD", "runner_commit": expected_commit,
               "system": platform.system(), "architecture": platform.machine(), "donors": [],
               "scope": "advertised refs and explicitly anchored commits; reachable Git objects and audited main snapshot bytes",
               "remaining": ["private native return archive custody", "historical LFS payloads/submodules and local-only Git refs/worktrees not proven", "off-volume redundancy", "final donor delta recapture at cutover"]}
    try:
        require(g.run("source_head", "rev-parse", "HEAD", cwd=source)[0].decode().strip() == sha(expected_commit), "wrong runner commit")
        require(g.run("source_clean", "status", "--porcelain", "--untracked-files=all", cwd=source)[0] == b"", "runner checkout not clean")
        receipt["runner_tree"] = g.run("source_tree", "rev-parse", "HEAD^{tree}", cwd=source)[0].decode().strip()
        receipt["git_version"] = g.run("git_version", "--version")[0].decode().strip()
        plans = load_plan(source, review)
        for role, url, donor, entries, anchors in plans:
            receipt["donors"].append(capture(g, role, url, donor, entries, anchors, custody, review))
        require(g.run("source_final_clean", "status", "--porcelain", "--untracked-files=all", cwd=source)[0] == b"", "runner checkout changed")
        require(g.run("source_final_head", "rev-parse", "HEAD", cwd=source)[0].decode().strip() == expected_commit, "runner HEAD changed")
        receipt["status"] = "PASS_GIT_CUSTODY_ONLY"
    except Exception as e:
        receipt["failure"] = str(e) if isinstance(e, Hold) else type(e).__name__
    write(review / "receipt.json", receipt)
    write(review / "commands.json", g.records)
    files = sorted(p for p in review.rglob("*") if p.is_file())
    write(review / "SHA256SUMS.json", {p.relative_to(review).as_posix(): {"bytes": p.stat().st_size, "sha256": file_digest(p)} for p in files})
    archive = output / "u00b-return.tar.gz"
    with tarfile.open(archive, "x:gz") as tar:
        for path in sorted(p for p in review.rglob("*") if p.is_file()):
            tar.add(path, arcname="review/" + path.relative_to(review).as_posix(), recursive=False)
    print(receipt["status"])
    print(f"Return metadata archive: {archive}")
    print(f"SHA-256: {file_digest(archive)}")
    return 0 if receipt["status"] == "PASS_GIT_CUSTODY_ONLY" else 1


def selftest():
    with tempfile.TemporaryDirectory(prefix="u00b-selftest-") as temp:
        root = Path(temp)
        logs, custody, review, origin = (root / n for n in ("logs", "custody", "review", "origin"))
        for p in (logs, custody, review, origin):
            p.mkdir()
        g = Git(logs)
        def git(*args):
            return g.run("fixture", *args, cwd=origin)[0]
        git("init", "-b", "main")
        git("config", "user.name", "Synthetic Test")
        git("config", "user.email", "test@example.invalid")
        (origin / "data").mkdir()
        (origin / "data/item").write_bytes(b"exact\x00bytes\n")
        (origin / "link").symlink_to("data/item")
        (origin / "data/lfs").write_text("version https://git-lfs.github.com/spec/v1\noid sha256:" + "a" * 64 + "\nsize 100\n")
        git("add", ".")
        git("commit", "-m", "initial")
        commit = git("rev-parse", "HEAD").decode().strip()
        tree = git("rev-parse", "HEAD^{tree}").decode().strip()
        git("tag", "-a", "v1", "-m", "annotated")
        git("branch", "audit")
        # Construct independent known expected rows without using inventory_rows.
        expected = [{"path": "data", "mode": "040000", "type": "tree", "sha": git("rev-parse", "HEAD:data").decode().strip()}]
        for name, mode, data in [("data/item", "100644", (origin / "data/item").read_bytes()), ("data/lfs", "100644", (origin / "data/lfs").read_bytes()), ("link", "120000", b"data/item")]:
            expected.append({"path": name, "mode": mode, "type": "blob", "size": len(data), "sha": hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()})
        (origin / "data/item").write_bytes(b"new main content\n")
        git("add", "data/item")
        git("commit", "-m", "advance main")
        result = capture(g, "fixture", origin.as_uri(), {"commit": commit, "tree": tree}, expected, [commit], custody, review)
        require(result["blob_count"] == 3 and result["remote_refs"] == 3 and result["snapshot_lfs_pointers"] == ["data/lfs"], "positive fixture mismatch")
        print("PASS bundle_restore_refs_tag_historical_snapshot_symlink_lfs")
        wrong = [dict(x) for x in expected]
        wrong[1]["size"] += 1
        try:
            inventory_rows(g, custody / "fixture.restore.git", commit, wrong)
        except Hold:
            print("PASS rejects_wrong_snapshot_metadata")
        else:
            raise Hold("wrong metadata accepted")
        try:
            check_repo(g, custody / "fixture.restore.git", {}, "refs/heads/main")
        except Hold:
            print("PASS rejects_missing_ref_inventory")
        else:
            raise Hold("missing refs accepted")
        try:
            refs_from_remote(b"0" * 40 + b"\trefs/heads/main\n")
        except Hold:
            print("PASS rejects_missing_remote_head")
        else:
            raise Hold("missing HEAD accepted")
    print("PASS_U00B_SELFTEST 4/4 (synthetic Git only)")
    return 0


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--selftest", action="store_true")
    parser.add_argument("--expected-commit")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.selftest:
        raise SystemExit(selftest())
    if not args.expected_commit or not args.output:
        parser.error("--expected-commit and --output required")
    raise SystemExit(run(Path(__file__).resolve().parents[1], args.expected_commit, args.output))
