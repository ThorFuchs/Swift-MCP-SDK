#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""SEC04-A isolated resolution only; no build, test, push, cleanup or admission.

The unchanged Linux ownership helper and diagnostic adapter must be supplied
from the reviewed tooling revision, next to this extracted script.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import signal
import subprocess
import sys

PLAN = "Docs/Release/Proposals/SEC04-SHIPPING-GRAPH-PLAN.json"
PLAN_BLOB = "e44606dc5242cb6e83c572f0a4d819358f082503"
HELPERS = {"rc1_diagnostic.py": "ea792924b1c690c382795470fc9c9f7f7efdded3",
           "qualification_support.py": "21ae112630b5e62d041b0c65a3f556742c32d3fb"}
ENTRY = 10 * 1024**3  # resolution only; not a new build entry policy
GUARD = 4 * 1024**3


def require(condition, message):
    if not condition:
        raise ValueError(message)


def blob(path):
    require(path.is_file() and not path.is_symlink(), "invalid input file")
    data = path.read_bytes()
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def read_json(path):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "duplicate JSON key")
            result[key] = value
        return result
    require(path.is_file() and not path.is_symlink(), "invalid JSON file")
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


def pins(lock):
    require(lock["version"] == 3, "unexpected lock format")
    rows = lock["pins"]
    result = {p["identity"]: p for p in rows}
    require(len(rows) == len(result) and all(
        p["kind"] == "remoteSourceControl" and
        set(p["state"]) == {"version", "revision"} and
        p["state"]["version"] and p["state"]["revision"] for p in rows),
        "noncanonical pin inventory")
    return result


def compare(before, after, spec):
    old, actual = pins(before), pins(after)
    expected = dict(old)
    require(len(old) == spec["pinCount"], "baseline pin count")
    changes = []
    for c in spec["intendedPinChanges"]:
        name = c["identity"]
        prior = old[name]
        require(prior["location"] == c["location"] and
                prior["state"] == {"version": c["oldVersion"], "revision": c["oldRevision"]},
                "baseline pin mismatch: " + name)
        expected[name] = {**prior, "state": {"version": c["expectedVersion"],
                                             "revision": c["expectedRevision"]}}
        changes.append(name)
    delta = {"added": sorted(actual.keys() - old.keys()),
             "removed": sorted(old.keys() - actual.keys()),
             "changed": sorted(k for k in old.keys() & actual.keys() if old[k] != actual[k]),
             "expected_changes": sorted(changes),
             "unexpected": sorted(k for k in actual.keys() | expected.keys()
                                  if actual.get(k) != expected.get(k))}
    return actual == expected, delta


def local_sdk_identity(sdk):
    # The manifest's explicit dependency name is not SwiftPM's filesystem
    # package identity. The selected clean worktree has a simple ASCII basename.
    name = sdk.name
    require(name.isascii() and name and not name.lower().endswith(".git") and
            all(c.isalnum() or c in "-_" for c in name),
            "unsupported local SDK checkout basename")
    return name.lower()


def local_sdk(node, sdk, field):
    require(node["identity"] == local_sdk_identity(sdk), "unexpected local dependency identity")
    require(node["name"] == "Swift-MCP-SDK", "unexpected local SDK manifest name")
    location = Path(node[field])
    require(location.is_absolute() and location.resolve(strict=True) == sdk,
            "unexpected local SDK location")


def audit(sdk, package, scratch, lock, graph_path, r, env):
    expected = pins(lock)
    local_identity = local_sdk_identity(sdk)
    require(local_identity not in expected, "local SDK identity collides with remote pin")
    graph = read_json(graph_path)
    observed = {}
    local_count = 0
    pending = list(graph["dependencies"])
    while pending:
        node = pending.pop()
        identity = node["identity"]
        if identity == local_identity:
            require(package != sdk, "unexpected SDK self dependency")
            local_sdk(node, sdk, "url")
            local_count += 1
        else:
            value = (r.normalized(node["url"]), node["version"])
            require(identity not in observed or observed[identity] == value,
                    "inconsistent dependency graph identity")
            observed[identity] = value
        pending.extend(node["dependencies"])
    require((local_count > 0) == (package != sdk), "local SDK graph entry missing")
    require(set(observed) == set(expected), "remote graph inventory mismatch")
    state = read_json(scratch / "workspace-state.json")
    rows = state["object"]["dependencies"]
    remote = []
    local = []
    for dep in rows:
        ref = dep["packageRef"]
        if ref["kind"] == "remoteSourceControl":
            remote.append(dep)
        else:
            require(ref["kind"] == "fileSystem" and package != sdk,
                    "unexpected non-remote workspace dependency")
            local_sdk(ref, sdk, "location")
            local.append(dep)
    require(len(local) == (0 if package == sdk else 1), "local workspace inventory mismatch")
    filtered = {**state, "object": {**state["object"], "dependencies": remote}}
    checkouts = r.workspace_checkouts(expected, filtered, scratch / "checkouts")
    for identity, pin in expected.items():
        require(observed[identity] == (r.normalized(pin["location"]), pin["state"]["version"]),
                "graph source/version mismatch: " + identity)
        checkout = checkouts[identity]
        require(r.git(checkout, "rev-parse", "HEAD", env=env) == pin["state"]["revision"],
                "checkout revision mismatch: " + identity)
        require(not r.git(checkout, "status", "--porcelain", "--untracked-files=all", env=env),
                "dirty dependency checkout: " + identity)
    return len(checkouts)


def self_test():
    from copy import deepcopy
    p = {"identity": "a", "kind": "remoteSourceControl", "location": "https://example.invalid/a.git",
         "state": {"version": "1.0.0", "revision": "old"}}
    q = {"identity": "b", "kind": "remoteSourceControl", "location": "https://example.invalid/b.git",
         "state": {"version": "1.0.0", "revision": "other"}}
    before = {"version": 3, "pins": [p, q]}
    spec = {"pinCount": 2, "intendedPinChanges": [{"identity": "a", "location": p["location"],
            "oldVersion": "1.0.0", "oldRevision": "old", "expectedVersion": "2.0.0",
            "expectedRevision": "new"}]}
    good = deepcopy(before)
    good["pins"][0]["state"] = {"version": "2.0.0", "revision": "new"}
    require(compare(before, good, spec)[0], "positive delta fixture")
    # Origin hash and ordering are not pin changes; actual lock bytes retained separately.
    alternate = {"version": 3, "originHash": "new", "pins": list(reversed(good["pins"]))}
    require(compare(before, alternate, spec)[0], "reordered delta fixture")
    for bad in (before, {"version": 3, "pins": good["pins"][:1]},
                {"version": 3, "pins": good["pins"] + [{**q, "identity": "c"}]},
                {"version": 3, "pins": [{**good["pins"][0], "location": "https://example.invalid/fork.git"}, q]},
                {"version": 3, "pins": [good["pins"][0], {**q, "state": {"version":"1.0.1","revision":"changed"}}]}):
        require(not compare(before, bad, spec)[0], "negative delta fixture accepted")
    try:
        compare(before, {"version":3,"pins":[good["pins"][0],good["pins"][0]]}, spec)
    except ValueError:
        pass
    else:
        raise ValueError("duplicate pin fixture accepted")
    print("PASS_SYNTHETIC_SEC04_PIN_DELTA_ONLY: 8 controls")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--sdk", type=Path)
    parser.add_argument("--run-dir", type=Path)
    parser.add_argument("--commit")
    parser.add_argument("--tree")
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args()
    self_test()
    if args.self_test:
        require(not args.execute, "self-test is isolated")
        return 0
    require(all((args.sdk, args.run_dir, args.commit, args.tree)), "explicit source/run identity required")
    for name, expected in HELPERS.items():
        require(blob(Path(__file__).resolve().parent / name) == expected, "helper mismatch: " + name)
    import rc1_diagnostic as r
    sdk = args.sdk.resolve(strict=True)
    out = args.run_dir.resolve()
    require(sdk == args.sdk and sdk.is_dir() and out == args.run_dir and out.parent.is_dir()
            and not out.exists() and not out.is_symlink() and sdk != out
            and sdk not in out.parents and out not in sdk.parents, "unexpected isolated paths")
    require(platform.system() == "Linux" and platform.machine() == "x86_64", "native x86_64 Linux required")
    distro = dict(l.split("=", 1) for l in Path("/etc/os-release").read_text().splitlines() if "=" in l and not l.startswith("#"))
    require(distro.get("ID","").strip('"') == "ubuntu" and
            distro.get("VERSION_ID","").strip('"') == "24.04", "Ubuntu 24.04 required")
    env = {"PATH":os.environ["PATH"], "HOME":os.environ["HOME"], "LANG":"C.UTF-8",
           "LC_ALL":"C.UTF-8", "GIT_TERMINAL_PROMPT":"0", "GIT_CONFIG_GLOBAL":"/dev/null",
           "GIT_CONFIG_NOSYSTEM":"1", "GIT_OPTIONAL_LOCKS":"0"}
    require(r.GUARD == GUARD, "live guard mismatch")
    def git(*parts):
        return r.git(sdk, *parts, env=env)
    require(git("rev-parse","--show-toplevel") == str(sdk) and
            git("rev-parse","HEAD") == args.commit and git("rev-parse","HEAD^{tree}") == args.tree,
            "exact source mismatch")
    require(not git("status","--porcelain","--untracked-files=all"), "source must be clean")
    detached = subprocess.run(["git","-C",str(sdk),"symbolic-ref","-q","HEAD"],
                              env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, "dedicated detached worktree required")
    require(not any((sdk / p).exists() for p in (".swiftpm/configuration/mirrors.json",
                ".swiftpm/configuration/registries.json")), "unreviewed resolver configuration")
    require(blob(sdk / PLAN) == PLAN_BLOB, "plan identity mismatch")
    model = read_json(sdk / PLAN)
    require(model["schema"] == "swift-mcp-sec04-shipping-graph-plan-v1", "unexpected plan schema")
    require(git("merge-base",model["base"]["commit"],args.commit) == model["base"]["commit"], "base ancestry mismatch")
    for m in model["manifests"]:
        require(blob(sdk/m["path"]) == m["proposedGitBlob"], "proposed manifest mismatch: "+m["path"])
    baseline = {}
    for spec in model["locks"]:
        path = spec["path"]
        require(blob(sdk/path) == spec["baselineGitBlob"], "baseline lock mismatch: "+path)
        baseline[path] = read_json(sdk/path)
    swift = r.read("swift","--version",env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "exact toolchain required")
    def capacity():
        return {str(p):r.free(p) for p in (Path("/"),sdk,out.parent)}
    require(min(capacity().values()) >= ENTRY, "resolution-only entry headroom HOLD")
    receipt = {"status":"READY_TO_ATTEMPT_RESOLUTION_ONLY", "sdk":args.commit, "tree":args.tree,
               "swift":swift,"entry_bytes":ENTRY,"live_guard_bytes":GUARD,
               "free_bytes":capacity(),"network_isolated":False,"packages":len(model["locks"])}
    print(json.dumps(receipt,indent=2))
    if not args.execute:
        return 0
    require(min(capacity().values()) >= ENTRY, "entry headroom before execution HOLD")
    r.enable_subreaper()
    for s in (signal.SIGTERM,signal.SIGINT,signal.SIGHUP):
        signal.signal(s,r.note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for name in ("home","tmp","cache"):
        (out/name).mkdir()
    env["HOME"],env["TMPDIR"],env["XDG_CACHE_HOME"] = str(out/"home"),str(out/"tmp"),str(out/"cache")
    result = {**receipt,"status":"HOLD","resolved":[],"build":"NOT_RUN","runtime":"NOT_RUN",
              "security_admission":"HOLD"}
    changed_paths = set()
    def save():
        (out/"summary.json").write_text(json.dumps(result,indent=2)+"\n")
    save()
    try:
        root_pins = None
        for i,spec in enumerate(model["locks"]):
            path = spec["path"]
            package = (sdk/path).parent
            label = f"{i+1:02d}-" + ("root" if package == sdk else package.name)
            stage = out/label
            stage.mkdir()
            scratch = stage/"scratch"
            scratch.mkdir()
            common = ["--package-path",str(package),"--scratch-path",str(scratch),
                      "--cache-path",str(out/"cache")]
            row = {"path":path,"status":"HOLD","before_sha256":r.digest(sdk/path)}
            result["resolved"].append(row)
            save()
            require(blob(sdk/path) == spec["baselineGitBlob"], "lock changed before its own resolution")
            (stage/"before.Package.resolved").write_bytes((sdk/path).read_bytes())
            code = r.run_owned(["swift","package",*common,"resolve"],"resolve",900,sdk,stage,env)
            if (sdk/path).is_file():
                (stage/"after.Package.resolved").write_bytes((sdk/path).read_bytes())
                row["after_sha256"] = r.digest(sdk/path)
            require(code == 0, "resolution failed: "+path)
            actual = read_json(sdk/path)
            ok, delta = compare(baseline[path],actual,spec)
            row["pin_delta"] = delta
            save()
            require(ok, "unexpected pin delta: "+path)
            code = r.run_owned(["swift","package",*common,"--disable-automatic-resolution",
                               "show-dependencies","--format","json"],"graph",300,sdk,stage,env)
            require(code == 0 and read_json(sdk/path) == actual, "graph command failed or lock changed")
            row["verified_remote_checkouts"] = audit(sdk,package,scratch,actual,stage/"graph.stdout",r,env)
            changed_paths.add(path)
            require(set(git("diff","--name-only","HEAD").splitlines()) == changed_paths and
                    not git("ls-files","--others","--exclude-standard"), "unexpected source delta")
            for m in model["manifests"]:
                require(blob(sdk/m["path"]) == m["proposedGitBlob"], "manifest changed")
            if i == 0:
                root_pins = pins(actual)
            elif spec["pinCount"] == 27:
                require(pins(actual) == root_pins, "full consumer pin mismatch")
            row["status"] = "RESOLUTION_ONLY"
            save()
        result["status"] = "RESOLUTION_ONLY_PENDING_REVIEW"
        return 0
    except (ValueError,RuntimeError,KeyError,TypeError,OSError,subprocess.SubprocessError) as error:
        result["error"] = str(error)
        return 1
    finally:
        result["final_free_bytes"] = capacity()
        result["changed_tracked_paths"] = git("diff","--name-only","HEAD").splitlines()
        save()
        print(json.dumps(result,indent=2))
        print("Raw receipts remain local; no build, upload or admission.",file=sys.stderr)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError,RuntimeError,KeyError,TypeError,OSError,subprocess.SubprocessError) as error:
        print("HOLD:",str(error),file=sys.stderr)
        sys.exit(1)
