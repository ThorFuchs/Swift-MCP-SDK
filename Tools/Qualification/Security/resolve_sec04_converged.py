#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Converged SEC04-A/B isolated resolution only; no build, test, push or admission.

Run only from the reviewed checkout. Use the unchanged sibling RemoteLinux
ownership helpers and the exact local identity/pin contract.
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

PLAN = "Docs/Release/Proposals/SEC04-CONVERGED-GRAPH-PLAN.json"
PLAN_BLOB = "fab855de7aec9bfaf5f6558c3f65b1720ad3f07d"
CONTRACT_BLOB = "4e01c1708c0fe9e72be6a7bc66f1456857114275"
V4_BLOB = "775717bfabf2891c1645c3248f30f69dd5c18156"
from sec04_contract import require, pins, local_sdk, local_sdk_identity, self_test
from sec04_graph_v4 import expected_lock, compare_v4, seed_bytes, origin_evidence, self_test_v4
HELPERS = {"rc1_diagnostic.py": "ea792924b1c690c382795470fc9c9f7f7efdded3",
           "qualification_support.py": "21ae112630b5e62d041b0c65a3f556742c32d3fb"}
ENTRY = 10 * 1024**3  # resolution only; not a new build entry policy
GUARD = 4 * 1024**3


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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--sdk", type=Path)
    parser.add_argument("--run-dir", type=Path)
    parser.add_argument("--commit")
    parser.add_argument("--tree")
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--host-window-confirmed", action="store_true")
    args = parser.parse_args()
    require(blob(Path(__file__).resolve().parent / "sec04_contract.py") == CONTRACT_BLOB,
            "contract helper mismatch")
    require(blob(Path(__file__).resolve().parent / "sec04_graph_v4.py") == V4_BLOB,
            "v4 graph helper mismatch")
    self_test()
    self_test_v4()
    if args.self_test:
        require(not args.execute, "self-test is isolated")
        return 0
    require(all((args.sdk, args.run_dir, args.commit, args.tree)), "explicit source/run identity required")
    helper_dir = Path(__file__).resolve().parents[1] / "RemoteLinux"
    for name, expected in HELPERS.items():
        require(blob(helper_dir / name) == expected, "helper mismatch: " + name)
    sys.path.insert(0, str(helper_dir))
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
    require(model["schema"] == "swift-mcp-sec04-converged-graph-plan-v4" and
            model["seedOriginPolicy"] == "SINGLE_ROOT_MANIFEST_SHA256_HARNESS_COMPUTED", "unexpected plan schema/policy")
    require(r.digest(sdk / "Package.resolved") == model["base"]["rootLockSHA256"],
            "IC04 root lock baseline mismatch")
    require(git("merge-base",model["base"]["commit"],args.commit) == model["base"]["commit"], "base ancestry mismatch")
    for m in model["manifests"]:
        require(blob(sdk/m["path"]) == m["proposedGitBlob"], "proposed manifest mismatch: "+m["path"])
        require(not list((sdk/m["path"]).parent.glob("Package@swift-*.swift")), "alternate manifest unsupported: "+m["path"])
    baseline = {}
    for spec in model["locks"]:
        path = spec["path"]
        require(blob(sdk/path) == spec["baselineGitBlob"], "baseline lock mismatch: "+path)
        baseline[path] = read_json(sdk/path)
    # Derive every target from its immutable baseline before touching a lock.
    require(len(model["locks"]) == len(baseline) == len(model["manifests"]) == 6 and
            {str((Path(s["path"]).parent / "Package.swift")) for s in model["locks"]} ==
            {m["path"] for m in model["manifests"]}, "six-package inventory mismatch")
    require(model["locks"][0]["path"] == "Package.resolved", "root must resolve first")
    require([s["pinCount"] for s in model["locks"]] == [27,27,27,27,13,13] and
            all(s["targetPinCount"] == 27 and len(s["intendedPinChanges"]) == 3
                for s in model["locks"]), "unexpected baseline/target population")
    seeded_paths = {"Examples/StdioServer/Package.resolved", "Tools/StdioFixture/Package.resolved"}
    require({s["path"] for s in model["locks"] if s["resolutionMode"] == "CANONICAL_ROOT_SEEDED"} ==
            seeded_paths, "unexpected seed scope")
    require(all(len(s["intendedPinAdditions"]) == (14 if s["path"] in seeded_paths else 0)
                for s in model["locks"]), "unexpected addition population")
    canonical = pins(expected_lock(baseline["Package.resolved"], model["locks"][0]))
    require(canonical["swift-json"]["state"] ==
            {"version": model["swiftJSON"]["version"], "revision": model["swiftJSON"]["revision"]},
            "canonical Swift-JSON mismatch")
    for spec in model["locks"]:
        require(pins(expected_lock(baseline[spec["path"]], spec)) == canonical,
                "target differs from canonical root: " + spec["path"])
    swift = r.read("swift","--version",env=env)
    require("Swift version 6.4.2 (swift-6.4.2-RELEASE)" in swift and
            "Target: x86_64-unknown-linux-gnu" in swift, "exact toolchain required")
    def capacity():
        return {str(p):r.free(p) for p in (Path("/"),sdk,out.parent)}
    require(min(capacity().values()) >= ENTRY, "resolution-only entry headroom HOLD")
    receipt = {"status":"READY_TO_ATTEMPT_RESOLUTION_ONLY", "sdk":args.commit, "tree":args.tree,
               "swift":swift,"entry_bytes":ENTRY,"live_guard_bytes":GUARD,
               "free_bytes":capacity(),"network_isolated":False,"packages":len(model["locks"]),
               "plan_blob":PLAN_BLOB,"baseline_pins":134,"target_pins":162,"seeded_packages":2}
    print(json.dumps(receipt,indent=2))
    if not args.execute:
        return 0
    require(args.host_window_confirmed, "explicit exclusive host window required")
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
    resolved_hashes = {}
    def save():
        temporary = out / "summary.json.tmp"
        temporary.write_text(json.dumps(result,indent=2)+"\n")
        os.replace(temporary, out/"summary.json")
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
            row = {"path":path,"status":"HOLD","before_sha256":r.digest(sdk/path),
                   "resolution_mode":spec["resolutionMode"],"baseline_pin_count":spec["pinCount"],
                   "target_pin_count":spec["targetPinCount"]}
            result["resolved"].append(row)
            result["active_package"] = path
            result["active_stage"] = "resolve"
            save()
            require(blob(sdk/path) == spec["baselineGitBlob"], "lock changed before its own resolution")
            (stage/"before.Package.resolved").write_bytes((sdk/path).read_bytes())
            manifest = package/"Package.swift"
            manifest_bytes = manifest.read_bytes()
            seed = None
            if path in seeded_paths:
                require(root_pins is not None and root_pins == canonical, "audited canonical root required")
                result["active_stage"] = "seed"
                save()
                seed = seed_bytes(baseline[path], spec, root_pins, manifest_bytes)
                (stage/"seed.Package.resolved").write_bytes(seed)
                row["seed_sha256"] = hashlib.sha256(seed).hexdigest()
                row["seed_origin_hash_source"] = "HARNESS_COMPUTED"
                row["seed_origin_hash"] = hashlib.sha256(manifest_bytes).hexdigest()
                save()
                temporary = (sdk/path).with_name("Package.resolved.sec04-seed.tmp")
                with temporary.open("xb") as target:
                    target.write(seed)
                os.replace(temporary, sdk/path)
                require(r.digest(sdk/path) == row["seed_sha256"], "seed write mismatch")
                result["active_stage"] = "resolve"
                save()
            code = r.run_owned(["swift","package",*common,"resolve"],"resolve",900,sdk,stage,env)
            if (sdk/path).is_file():
                (stage/"after.Package.resolved").write_bytes((sdk/path).read_bytes())
                row["after_sha256"] = r.digest(sdk/path)
            require(code == 0, "resolution failed: "+path)
            actual = read_json(sdk/path)
            ok, delta = compare_v4(baseline[path],actual,spec)
            row["pin_delta"] = delta
            save()
            require(ok and pins(actual) == canonical, "unexpected pin delta: "+path)
            require(manifest.read_bytes() == manifest_bytes, "manifest changed during resolution")
            row["origin_evidence"] = origin_evidence((stage/"after.Package.resolved").read_bytes(),
                                                     manifest_bytes, seed)
            save()
            result["active_stage"] = "graph"
            save()
            code = r.run_owned(["swift","package",*common,"--disable-automatic-resolution",
                               "show-dependencies","--format","json"],"graph",300,sdk,stage,env)
            require(code == 0 and read_json(sdk/path) == actual and
                    r.digest(sdk/path) == row["after_sha256"], "graph command failed or lock changed")
            result["active_stage"] = "audit"
            save()
            row["verified_remote_checkouts"] = audit(sdk,package,scratch,actual,stage/"graph.stdout",r,env)
            resolved_hashes[path] = row["after_sha256"]
            for prior_path, prior_hash in resolved_hashes.items():
                require(r.digest(sdk/prior_path) == prior_hash, "resolved lock changed: "+prior_path)
            changed_paths.add(path)
            require(set(git("diff","--name-only","HEAD").splitlines()) == changed_paths and
                    not git("ls-files","--others","--exclude-standard"), "unexpected source delta")
            for m in model["manifests"]:
                require(blob(sdk/m["path"]) == m["proposedGitBlob"], "manifest changed")
            if i == 0:
                root_pins = pins(actual)
            else:
                require(pins(actual) == root_pins, "full consumer pin mismatch")
            row["status"] = "RESOLUTION_ONLY"
            result.pop("active_package", None)
            result.pop("active_stage", None)
            save()
        require(len(resolved_hashes) == 6 and all(
            r.digest(sdk/path) == digest for path,digest in resolved_hashes.items()),
            "final six-lock integrity mismatch")
        result["final_lock_sha256"] = resolved_hashes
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
