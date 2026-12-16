#!/usr/bin/env python3
"""Recreate original qualification commit objects from the verified remote trees.

Run in a full clone containing the two CPW03 custody branches. Does not check out,
modify tracked files, fetch, push, or execute historical code. Writes local Git
objects and creates only the two explicit custody refs with --restore.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

HEX = re.compile(r"[0-9a-f]{40}\Z")
ZERO = "0" * 40

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    parser.add_argument("--record", type=Path, default=Path(__file__).with_name("source-custody.json"))
    parser.add_argument("--restore", action="store_true", help="write original commit objects and create local custody refs")
    args = parser.parse_args()
    record = json.loads(args.record.read_text(encoding="utf-8"))
    def require(ok, message):
        if not ok:
            raise ValueError(message)
    def git(*argv, raw=None):
        return subprocess.check_output(["git", "-C", str(args.repo), *argv], input=raw, stderr=subprocess.PIPE).decode("ascii").strip()
    require(record["schema"] == "swift-mcp-sdk.t48-source-custody.v1", "unknown record schema")
    require(record["repository"] == "ThorFuchs/Swift-MCP-SDK", "unexpected repository")
    require(len(record["commits"]) == 8, "wrong commit count")
    require(git("rev-parse", record["base"] + "^{tree}") == record["base_tree"], "base tree mismatch")
    original_parent = remote_parent = record["base"]
    validated = []
    for c in record["commits"]:
        for key in ("original", "remote", "tree", "original_parent", "remote_parent"):
            require(HEX.fullmatch(c[key]), f"invalid {key}")
        require(c["original_parent"] == original_parent and c["remote_parent"] == remote_parent, "nonlinear record")
        require(git("rev-parse", c["remote"] + "^{tree}") == c["tree"], "remote tree mismatch")
        require(git("rev-list", "--parents", "-n", "1", c["remote"]).split() == [c["remote"], remote_parent], "remote parent mismatch")
        for change in c["changed_blobs"]:
            row = git("ls-tree", c["remote"], "--", change["path"])
            require(row == f'{change["mode"]} {change["type"]} {change["sha"]}\t{change["path"]}', "changed blob mismatch")
        raw = base64.b64decode(c["raw_commit_base64"], validate=True)
        digest = hashlib.sha1(f"commit {len(raw)}\0".encode() + raw).hexdigest()
        require(digest == c["original"], "original commit bytes mismatch")
        header, _ = raw.split(b"\n\n", 1)
        require(header.splitlines()[0] == b"tree " + c["tree"].encode(), "raw tree mismatch")
        require([line for line in header.splitlines() if line.startswith(b"parent ")] == [b"parent " + original_parent.encode()], "raw parent mismatch")
        validated.append((c, raw))
        original_parent, remote_parent = c["original"], c["remote"]
    targets = record["refs"]
    require(len(targets) == 2, "wrong ref count")
    expected = {"refs/heads/custody/rc1-cpw03-d4-original": validated[5][0], "refs/heads/custody/rc1-cpw03-d5-original": validated[7][0]}
    pending = []
    for target in targets:
        ref = target["restore_ref"]
        require(ref in expected, "unapproved recovery ref")
        c = expected.pop(ref)
        require(target["original"] == c["original"] and target["remote"] == c["remote"], "ref target mismatch")
        proc = subprocess.run(["git", "-C", str(args.repo), "show-ref", "--verify", "--hash", ref], capture_output=True, text=True)
        if proc.returncode == 0:
            require(proc.stdout.strip() == target["original"], "existing recovery ref differs; refuse overwrite")
        else:
            require(proc.returncode == 1 or proc.returncode == 128, "cannot inspect ref")
            pending.append(target)
    require(not expected, "missing recovery ref")
    if args.restore:
        for c, raw in validated:
            require(git("hash-object", "-t", "commit", "-w", "--stdin", raw=raw) == c["original"], "write identity mismatch")
            require(git("rev-parse", c["original"] + "^{tree}") == c["tree"], "restored tree mismatch")
        if pending:
            commands = "".join(f'create {t["restore_ref"]} {t["original"]}\n' for t in pending)
            git("update-ref", "--stdin", raw=commands.encode("ascii"))
        for t in targets:
            require(git("rev-parse", t["restore_ref"]) == t["original"], "restored ref mismatch")
    print(json.dumps({"status": "ORIGINAL_COMMITS_RESTORED" if args.restore else "CUSTODY_RECORD_VERIFIED_READ_ONLY", "commits": len(validated), "refs": targets, "native_qualification": "NOT_RUN"}, indent=2))

if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as exc:
        print(f"CUSTODY_HOLD: {exc}", file=sys.stderr)
        sys.exit(1)
