#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""U02.1 disposable graph, floor and WASI probes; no donor writes or release claims."""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import shutil
import subprocess
import tarfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PLAN = json.loads((HERE / "plan.json").read_text())
TARGETS = {t["name"]: t for t in json.loads(
    (ROOT / "Docs/Migration/Audit/target-map.json").read_text())["targets"]}

def check(ok, message):
    if not ok:
        raise RuntimeError(message)

def sha256(p):
    with p.open("rb") as f:
        h = hashlib.sha256()
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()

def writej(p, data):
    p.write_text(json.dumps(data, sort_keys=True, indent=2) + "\n", encoding="utf-8")

def swift_string(s):
    return json.dumps(s, ensure_ascii=True)

def tree_closure(roots):
    result = set()
    def visit(name):
        if name not in result:
            result.add(name)
            for dep in TARGETS[name]["internal_dependencies"]:
                visit(dep)
    for name in roots:
        visit(name)
    return result

def subject_manifest(variant):
    names = set(PLAN["variants"][variant])
    check(tree_closure(names) == names, "incomplete internal closure")
    declarations, products, deps = [], [], set()
    for name in sorted(names):
        t = TARGETS[name]
        inputs = [swift_string(x) for x in t["internal_dependencies"]]
        for x in t["external_products"]:
            package = x["package"].lower()
            deps.add(package)
            condition = x["platform_condition"]
            check(condition in (None, ".linux"), "unreviewed condition")
            platforms = ".linux, .wasi" if variant == "wire" and package == "swift-crypto" else ".linux"
            tail = ", condition: .when(platforms: [" + platforms + "])" if condition else ""
            inputs.append(".product(name: " + swift_string(x["product"]) +
                          ", package: " + swift_string(package) + tail + ")")
        resources = ', resources: [.copy("Resources")]' if name == "MCPProtocol" else ""
        declarations.append(".target(name: " + swift_string(name) + ", dependencies: [" +
                            ", ".join(inputs) + "]" + resources + ")")
        if t["public_product"]:
            products.append(".library(name: " + swift_string(t["public_product"]) +
                            ", targets: [" + swift_string(name) + "])")
    packages = []
    for identity in sorted(deps):
        pin = PLAN["direct_pins"][identity]
        traits = ", traits: []" if identity in {"swift-http-server", "swift-http-api-proposal"} else ""
        packages.append(".package(url: " + swift_string(pin["url"]) + ", exact: " +
                        swift_string(pin["version"]) + traits + ")")
    return ("// swift-tools-version: 6.4\nimport PackageDescription\n"
            "let package = Package(name: \"MCPPlatformSubject\", platforms: [.macOS(.v15), .iOS(.v18)],\n"
            "products: [\n" + ",\n".join(products) + "\n],\ndependencies: [\n" +
            ",\n".join(packages) + "\n],\ntargets: [\n" + ",\n".join(declarations) +
            "\n], swiftLanguageModes: [.v6])\n"), deps

def consumer_manifest(variant, executable):
    selected = ["MCPProtocol"] if variant == "wire" else PLAN["native_products"]
    products = [".product(name: " + swift_string(n) + ', package: "MCPPlatformSubject")' for n in selected]
    products.append('.product(name: "JSON", package: "swift-json")')
    p = PLAN["direct_pins"]["swift-json"]
    return ("// swift-tools-version: 6.4\nimport PackageDescription\n"
            "let package = Package(name: " + swift_string(executable) +
            ", platforms: [.macOS(.v15), .iOS(.v18)], "
            "products: [.executable(name: " + swift_string(executable) +
            ", targets: [" + swift_string(executable) + "])], dependencies: ["
            '.package(name: "MCPPlatformSubject", path: "../subject"), '
            ".package(url: " + swift_string(p["url"]) + ", exact: " + swift_string(p["version"]) +
            ")], targets: [.executableTarget(name: " + swift_string(executable) +
            ", dependencies: [" + ", ".join(products) + "])], swiftLanguageModes: [.v6])\n")

def selftest():
    check(len(TARGETS) == 21, "target count")
    for variant, count in (("full", 21), ("mobile", 8), ("wire", 2)):
        manifest, deps = subject_manifest(variant)
        check(len(PLAN["variants"][variant]) == count, "variant count")
        check(manifest.count(".target(name:") == count and "revision:" not in manifest and "branch:" not in manifest,
              "manifest shape")
        if variant != "full":
            check("swift-subprocess" not in deps, "desktop dependency in lean graph")
        if variant == "wire":
            check(deps == {"swift-json", "swift-crypto"} and ".wasi" in manifest, "wire dependency closure")
            check("MCPJSONSchemaAdapter" in manifest and 'library(name: "MCPJSONSchemaAdapter"' not in manifest,
                  "private adapter product leak")
    print("SELFTEST_PASS static graph and manifest generation only")

class Run:
    def __init__(self, path):
        self.path = path
        self.review = path / "review"
        self.logs = path / "private-logs"
        self.review.mkdir()
        self.logs.mkdir()
        self.stages = []
        self.env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_NO_REPLACE_OBJECTS="1")
        for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY",
                    "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR", "GIT_NAMESPACE"):
            self.env.pop(key, None)
    def run(self, label, cmd, cwd=None, timeout=3600):
        log = self.logs / (label + ".log")
        start = time.monotonic()
        print("RUN", label, flush=True)
        try:
            with log.open("wb") as stream:
                p = subprocess.run(cmd, cwd=cwd, env=self.env, stdout=stream, stderr=subprocess.STDOUT,
                                   timeout=timeout, check=False)
            rc = p.returncode
        except subprocess.TimeoutExpired:
            rc = 124
        except OSError as e:
            log.write_text(type(e).__name__ + "\n")
            rc = 127
        data = {"name": label, "exit": rc, "log": log.name,
                "sha256": sha256(log), "bytes": log.stat().st_size,
                "seconds": round(time.monotonic() - start, 3)}
        self.stages.append(data)
        print("EXIT", label, rc, flush=True)
        check(rc == 0, label + ": exit " + str(rc))
        return log
    def git(self, cwd, *args):
        return subprocess.check_output(["git", "-c", "core.hooksPath=/dev/null", *args], cwd=cwd, env=self.env,
                                       stderr=subprocess.DEVNULL, timeout=120)
    def capture(self, roles):
        results = {}
        for d in PLAN["donors"]:
            role = d["role"]
            if role not in roles:
                continue
            path = self.path / ("donor-" + role)
            self.run(role + "-clone", ["git", "-c", "core.hooksPath=/dev/null", "clone", "--no-checkout",
                     "https://github.com/" + d["repository"] + ".git", str(path)])
            self.run(role + "-fetch-anchor", ["git", "-C", str(path), "fetch", "--no-tags", "origin", d["commit"]])
            check(self.git(path, "rev-parse", d["commit"] + "^{tree}").decode().strip() == d["tree"], "donor tree mismatch")
            results[role] = (path, d["commit"])
        return results
    def materialize(self, case, variant, executable, donors):
        base = self.path / case
        subject, consumer = base / "subject", base / "consumer"
        subject.mkdir(parents=True)
        consumer.mkdir()
        records = []
        names = PLAN["variants"][variant]
        for name in names:
            t = TARGETS[name]
            role = t["donor"]
            repo, commit = donors[role]
            prefix = t["source_directory"]
            entries = self.git(repo, "ls-tree", "-r", "-z", commit, "--", prefix)
            expected = json.loads((ROOT / "Docs/Migration/Inventory" / (role + "-tree.json")).read_text())["entries"]
            expected = {x["path"]: x for x in expected if x["type"] == "blob" and x["path"].startswith(prefix + "/")}
            seen = set()
            for item in entries.split(b"\0"):
                if not item:
                    continue
                meta, rawpath = item.split(b"\t", 1)
                mode, kind, oid = meta.decode().split()
                namepath = rawpath.decode("utf-8")
                pp = PurePosixPath(namepath)
                check(not pp.is_absolute() and ".." not in pp.parts and namepath in expected and namepath not in seen,
                      "unexpected source path")
                check(kind == "blob" and mode in {"100644", "100755"}, "unexpected source mode")
                record = expected[namepath]
                check(record["sha"] == oid and record["mode"] == mode, "source identity mismatch")
                data = self.git(repo, "cat-file", "blob", oid)
                check(len(data) == record["size"] and hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest() == oid,
                      "source bytes mismatch")
                out = subject.joinpath(*pp.parts)
                check(not out.exists(), "source path collision")
                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_bytes(data)
                out.chmod(int(mode[-3:], 8))
                records.append({"role": role, "commit": commit, "path": namepath, "mode": mode,
                                "blob": oid, "bytes": len(data), "sha256": sha256(out)})
                seen.add(namepath)
            check(seen == set(expected) and len(seen) == t["file_count"], "source inventory incomplete: " + name)
        manifest, deps = subject_manifest(variant)
        (subject / "Package.swift").write_text(manifest)
        (consumer / "Package.swift").write_text(consumer_manifest(variant, executable))
        dest = consumer / "Sources" / executable
        dest.mkdir(parents=True)
        for file in ("WireWitnesses.swift", executable + ".swift"):
            shutil.copyfile(HERE / "Probes" / file, dest / file)
        writej(self.review / (case + "-sources.json"), records)
        for part in (subject, consumer):
            shutil.copyfile(part / "Package.swift", self.review / (case + "-" + part.name + ".swift"))
        return subject, consumer, deps
    def verify_inputs(self, case, subject, consumer, executable):
        records = json.loads((self.review / (case + "-sources.json")).read_text())
        actual = {p.relative_to(subject).as_posix() for p in (subject / "Sources").rglob("*") if p.is_file()}
        check(actual == {r["path"] for r in records}, "subject source population changed")
        for record in records:
            p = subject / record["path"]
            check(not p.is_symlink() and p.stat().st_size == record["bytes"] and
                  sha256(p) == record["sha256"] and p.stat().st_mode & 0o777 == int(record["mode"][-3:], 8),
                  "subject source changed: " + record["path"])
        for package in (subject, consumer):
            check((package / "Package.swift").read_bytes() ==
                  (self.review / (case + "-" + package.name + ".swift")).read_bytes(), "manifest changed")
        for name in ("WireWitnesses.swift", executable + ".swift"):
            check((consumer / "Sources" / executable / name).read_bytes() ==
                  (HERE / "Probes" / name).read_bytes(), "consumer source changed")
    def resolve(self, case, package, scratch):
        common = ["--package-path", str(package), "--scratch-path", str(scratch)]
        self.run(case + "-manifest", ["swift", "package", *common, "dump-package"])
        self.run(case + "-resolve", ["swift", "package", *common, "resolve"])
        self.run(case + "-graph", ["swift", "package", *common, "show-dependencies", "--format", "json"])
        return self.capture_pins(case, package, scratch)
    def capture_pins(self, case, package, scratch):
        lock = package / "Package.resolved"
        check(lock.is_file(), "missing actual Package.resolved")
        pins = json.loads(lock.read_text())["pins"]
        records = {}
        checkouts = scratch / "checkouts"
        for pin in pins:
            key = pin["identity"].lower()
            check(key not in records, "duplicate pin")
            location = pin["location"]
            check(location.startswith("https://") and "@" not in location.split("/")[2], "unexpected credential-bearing/non-HTTPS location")
            state = pin["state"]
            check(state.get("version") and not state.get("branch"), "non-versioned external resolution")
            matches = [p for p in checkouts.iterdir() if p.name.lower() == key]
            check(len(matches) == 1, "checkout not located: " + key)
            checkout = matches[0]
            head = self.git(checkout, "rev-parse", "HEAD").decode().strip()
            tree = self.git(checkout, "rev-parse", "HEAD^{tree}").decode().strip()
            check(head == state["revision"] and not self.git(checkout, "status", "--porcelain", "--untracked-files=all"),
                  "dirty or different checkout: " + key)
            if key in PLAN["direct_pins"]:
                expected = PLAN["direct_pins"][key]
                check((state["version"], head, location.rstrip("/")) ==
                      (expected["version"], expected["revision"], expected["url"].rstrip("/")), "direct pin drift: " + key)
            records[key] = {"version": state["version"], "revision": head, "tree": tree}
        check("swift-json" in records, "missing JSON pin")
        writej(self.review / (case + "-pins.json"), records)
        shutil.copyfile(lock, self.review / (case + "-Package.resolved"))
        return records
    def build(self, label, package, scratch, executable, configuration, extra=()):
        common = ["--package-path", str(package), "--scratch-path", str(scratch), "--force-resolved-versions",
                  "-c", configuration, *extra]
        self.run(label + "-build", ["swift", "build", *common, "--product", executable, "-j", "2"])
        out = self.run(label + "-bin-path", ["swift", "build", *common, "--show-bin-path"])
        paths = [Path(line.strip()) for line in out.read_text().splitlines() if line.strip().startswith("/")]
        paths = [p for p in paths if p.is_dir() and scratch.resolve() in p.resolve().parents]
        check(len(paths) == 1, "invalid or ambiguous build product directory")
        return paths[0]
    def witness(self, label, cmd, cases, terminal=None):
        log = self.run(label, cmd, timeout=600)
        lines = log.read_text(errors="replace").splitlines()
        actual = [m.group(1) for line in lines if (m := re.fullmatch(r"CASE ([a-z_]+) PASS", line))]
        check(sorted(actual) == sorted(cases) and (terminal is None or lines.count(terminal) == 1),
              "missing/duplicate execution witnesses: " + label)
        writej(self.review / (label + "-cases.json"), {"cases": actual, "terminal": terminal})
    def finish(self, receipt):
        writej(self.review / "receipt.json", receipt)
        writej(self.review / "stages.json", self.stages)
        files = sorted(p for p in self.review.rglob("*") if p.is_file())
        writej(self.review / "SHA256SUMS.json", {p.relative_to(self.review).as_posix():
               {"bytes": p.stat().st_size, "sha256": sha256(p)} for p in files})
        archive = self.path / "u02-1-return.tar.gz"
        with tarfile.open(archive, "x:gz") as t:
            for p in sorted(self.review.rglob("*")):
                if p.is_file():
                    t.add(p, arcname="review/" + p.relative_to(self.review).as_posix(), recursive=False)
        print(receipt["status"], "RETURN_ARCHIVE=" + str(archive), "SHA256=" + sha256(archive), sep="\n")

def main():
    os.umask(0o077)
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--lane", choices=["graph", "floor", "wasm"])
    ap.add_argument("--variant", choices=["full", "mobile"], default="mobile")
    ap.add_argument("--expected-commit")
    ap.add_argument("--output", type=Path)
    ap.add_argument("--sdk-archive", type=Path)
    args = ap.parse_args()
    selftest()
    if args.selftest:
        return 0
    check(args.lane and args.expected_commit and args.output, "lane, exact source commit and new absolute output required")
    check(re.fullmatch(r"[a-f0-9]{40}", args.expected_commit), "expected commit format")
    output = args.output
    check(output.is_absolute() and output.parent.is_dir() and ROOT not in output.resolve().parents and output.resolve() != ROOT,
          "output must be new absolute path outside source in existing storage")
    output.mkdir(mode=0o700, exist_ok=False)
    r = Run(output)
    receipt = {"schema": 1, "gate": "U02.1", "lane": args.lane, "variant": args.variant,
               "status": "HOLD", "source": args.expected_commit, "host": platform.system(),
               "arch": platform.machine(), "results": [], "scope": PLAN["scope"], "limitations": PLAN["limitations"]}
    try:
        check(r.git(ROOT, "rev-parse", "HEAD").decode().strip() == args.expected_commit and
              not r.git(ROOT, "status", "--porcelain", "--untracked-files=all"), "source checkout identity/cleanliness")
        receipt["tree"] = r.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
        check(r.git(ROOT, "hash-object", "Docs/Migration/Audit/target-map.json").decode().strip() == PLAN["source_map_blob"],
              "source map drift")
        check(r.git(ROOT, "hash-object", "Docs/Architecture/dependency-plan.json").decode().strip() == PLAN["dependency_plan_blob"],
              "dependency plan drift")
        version = r.run("swift-version", ["swift", "--version"]).read_text()
        receipt["swift"] = version.strip()
        check("Swift version 6.4.2" in version, "matching Swift 6.4.2 required")
        if args.lane == "floor":
            check(platform.system() == "Darwin" and platform.machine() == "arm64", "Apple floor lane requires macOS ARM64")
            receipt["macos"] = r.run("macos-version", ["sw_vers"]).read_text().strip()
            receipt["xcode"] = r.run("xcode-version", ["xcodebuild", "-version"]).read_text().strip()
            check(receipt["xcode"].startswith("Xcode 27.2\n"), "expected Xcode 27.2")
        if args.lane == "wasm":
            check("swift-6.4.2-RELEASE" in version, "use matching Swift.org toolchain, not Apple-only compiler")
            sdk = r.run("swift-sdk-list", ["swift", "sdk", "list"]).read_text()
            check(PLAN["wasm"]["sdk"] in sdk, "matching WASI SDK not installed")
            receipt["sdk_list"] = sdk.strip()
            receipt["sdk_archive_sha256"] = sha256(args.sdk_archive) if args.sdk_archive else None
            if args.sdk_archive:
                check(receipt["sdk_archive_sha256"] == PLAN["wasm"]["archive_sha256"], "SDK archive identity mismatch")
            receipt["node"] = r.run("node-version", ["node", "--version"]).read_text().strip()
            receipt["wasmkit"] = r.run("wasmkit-version", ["wasmkit", "--version"]).read_text().strip()
            check(receipt["node"] == "v" + PLAN["wasm"]["node"] and PLAN["wasm"]["wasmkit"] in receipt["wasmkit"],
                  "unreviewed WASI host version")
        variants = ["full", "mobile", "wire"] if args.lane == "graph" else ["wire"] if args.lane == "wasm" else [args.variant]
        roles = {TARGETS[n]["donor"] for v in variants for n in PLAN["variants"][v]}
        donors = r.capture(roles)
        for variant in variants:
            executable = {"graph": "GraphProbe", "floor": "FloorProbe", "wasm": "WasmProbe"}[args.lane]
            case = args.lane + "-" + variant
            result = {"case": case, "status": "HOLD"}
            receipt["results"].append(result)
            subject = consumer = None
            try:
                subject, consumer, deps = r.materialize(case, variant, executable, donors)
                r.verify_inputs(case, subject, consumer, executable)
                scratch = consumer / ".build"
                before = r.resolve(case, consumer, scratch)
                result["resolved"] = sorted(before)
                result["desktop_subprocess_resolved"] = "swift-subprocess" in before
                result["native_http_resolved"] = "swift-nio" in before
                result["sqlite_resolved"] = "swift-sqlite" in before
                selected = ["MCPProtocol"] if variant == "wire" else PLAN["native_products"]
                required = {x["package"].lower() for n in tree_closure(selected)
                            for x in TARGETS[n]["external_products"] if x["platform_condition"] is None}
                if args.lane == "wasm" or platform.system() == "Linux":
                    required.add("swift-crypto")
                check(required.issubset(before), "required dependency missing from resolution")
                if variant != "full":
                    check("swift-subprocess" not in before and "swift-sqlite" not in before, "lean graph contains excluded package")
                if variant == "wire":
                    check("swift-nio" not in before and "async-http-client" not in before, "native network in wire graph")
                if args.lane == "graph":
                    # Resolution-only control. Full and lean select identical native products.
                    result["status"] = "PASS_RESOLUTION_ONLY"
                elif args.lane == "floor":
                    destinations = [("macos", "arm64-apple-macosx15.0", "macosx"),
                                    ("ios-device", "arm64-apple-ios18.0", "iphoneos"),
                                    ("ios-simulator", "arm64-apple-ios18.0-simulator", "iphonesimulator")]
                    for dest, triple, sdk in destinations:
                        sdk_path = r.run(case + "-" + dest + "-sdk", ["xcrun", "--sdk", sdk, "--show-sdk-path"]).read_text().strip()
                        for config in ("debug", "release"):
                            label = case + "-" + dest + "-" + config
                            binpath = r.build(label, consumer, scratch, executable, config, ["--triple", triple, "--sdk", sdk_path])
                            binary = binpath / executable
                            check(binary.is_file(), "linked executable missing")
                            shutil.copyfile(r.run(label + "-load-commands", ["otool", "-l", str(binary)]), r.review / (label + "-load-commands.txt"))
                            writej(r.review / (label + "-binary.json"), {"sha256": sha256(binary), "triple": triple, "sdk": sdk_path})
                            if dest == "macos":
                                r.witness(label + "-execute", [str(binary)], PLAN["wire_cases"] + PLAN["floor_cases"],
                                          "FLOOR_PROBE_PASS cases=14")
                            check(r.capture_pins(label + "-post", consumer, scratch) == before, "dependency drift")
                    result["status"] = "PASS_CROSS_LINK_AND_CURRENT_MAC_RUNTIME_ONLY"
                else:
                    for config in ("debug", "release"):
                        label = case + "-" + config
                        binpath = r.build(label, consumer, scratch, executable, config, ["--swift-sdk", PLAN["wasm"]["sdk"]])
                        binary = binpath / (executable + ".wasm")
                        check(binary.is_file(), "WASI linked command missing")
                        stage = output / (label + "-runtime")
                        stage.mkdir()
                        shutil.copyfile(binary, stage / binary.name)
                        for suffix in ("_MCPProtocol.bundle", "_JSONSchema.bundle"):
                            bundles = [p for p in binpath.iterdir() if p.is_dir() and p.name.endswith(suffix)]
                            check(len(bundles) == 1, "missing or ambiguous owned resource bundle: " + suffix)
                            check(not any(p.is_symlink() for p in bundles[0].rglob("*")), "unexpected bundle symlink")
                            shutil.copytree(bundles[0], stage / bundles[0].name)
                        command = stage / binary.name
                        writej(r.review / (label + "-runtime-inputs.json"), {p.relative_to(stage).as_posix():
                               {"sha256": sha256(p), "bytes": p.stat().st_size} for p in stage.rglob("*") if p.is_file()})
                        imports = r.run(label + "-imports", ["node", str(HERE / "run-node.mjs"), str(command), "imports"])
                        shutil.copyfile(imports, r.review / (label + "-imports.json"))
                        r.witness(label + "-node", ["node", str(HERE / "run-node.mjs"), str(command)], PLAN["wire_cases"], "WIRE_PROBE_PASS cases=9")
                        r.witness(label + "-wasmkit", ["wasmkit", "run", "--dir", str(stage), str(command), "positive"], PLAN["wire_cases"], "WIRE_PROBE_PASS cases=9")
                        r.witness(label + "-node-no-resources", ["node", str(HERE / "run-node.mjs"), str(command), "missing-resources"], ["missing_resources"])
                        r.witness(label + "-wasmkit-no-resources", ["wasmkit", "run", str(command), "missing-resources"], ["missing_resources"])
                        check(r.capture_pins(label + "-post", consumer, scratch) == before, "dependency drift")
                    # Private adapter: compile as its own target, never export a new product.
                    adapter_scratch = subject / ".build"
                    adapter_before = r.resolve(case + "-adapter", subject, adapter_scratch)
                    for config in ("debug", "release"):
                        label = case + "-adapter-" + config
                        r.run(label, ["swift", "build", "--package-path", str(subject), "--scratch-path", str(adapter_scratch),
                              "--swift-sdk", PLAN["wasm"]["sdk"], "--force-resolved-versions", "-c", config,
                              "--target", "MCPJSONSchemaAdapter", "-j", "2"])
                        check(r.capture_pins(label + "-post", subject, adapter_scratch) == adapter_before, "adapter pin drift")
                    result["status"] = "PASS_SCOPED_W0_FEASIBILITY"
            except Exception as error:
                result["status"] = "HOLD"
                result["failure"] = str(error) if isinstance(error, RuntimeError) else type(error).__name__
            finally:
                if subject is not None and consumer is not None:
                    try:
                        r.verify_inputs(case, subject, consumer, executable)
                        result["source_recheck"] = "PASS"
                    except Exception:
                        result["source_recheck"] = "FAIL"
                        result["status"] = "HOLD"
        check(r.git(ROOT, "rev-parse", "HEAD").decode().strip() == args.expected_commit and
              not r.git(ROOT, "status", "--porcelain", "--untracked-files=all"), "runner source drift")
        if all(x["status"].startswith("PASS_") for x in receipt["results"]):
            receipt["status"] = "PASS_SCOPED_DIAGNOSTIC_ONLY"
    except Exception as error:
        receipt["failure"] = str(error) if isinstance(error, RuntimeError) else type(error).__name__
    r.finish(receipt)
    return 0 if receipt["status"] == "PASS_SCOPED_DIAGNOSTIC_ONLY" else 1

if __name__ == "__main__":
    raise SystemExit(main())
