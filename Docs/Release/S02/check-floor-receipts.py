#!/usr/bin/env python3
"""Check the pinned mobile FloorProbe return without executing a binary."""

import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import stat
import struct
import sys


SOURCE = "fd6b52b6fe1920a2fd1860e69471e5682a072e62"
TREE = "a71468c8be22ea4317203fefdeb2629ea18d0935"
CASE = "floor-mobile"
DESTINATIONS = {
    "macos": ("arm64-apple-macosx15.0", 1, (15, 0, 0)),
    "ios-device": ("arm64-apple-ios18.0", 2, (18, 0, 0)),
    "ios-simulator": ("arm64-apple-ios18.0-simulator", 7, (18, 0, 0)),
}
LEGS = {f"{CASE}-{dest}-{config}": expected for dest, expected in DESTINATIONS.items()
        for config in ("debug", "release")}
WITNESSES = {
    "exact_integer", "scalar_identity", "invalid_id", "header_declaration",
    "frozen_resource", "corrupt_schema", "schema_positive", "schema_negative",
    "budget_failure", "core_server", "http_client", "http_server",
    "server_authorization", "client_token_store",
}


def require(result, message):
    if not result:
        raise ValueError(message)


def unique_pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def decode(data):
    return json.loads(data, object_pairs_hook=unique_pairs)


def version(encoded):
    return encoded >> 16, (encoded >> 8) & 255, encoded & 255


def exec_commands(stream):
    # mach-o/loader.h and mach/machine.h. The pinned lane emits thin arm64 MH_EXECUTE.
    header = stream.read(32)
    require(len(header) == 32, "truncated Mach-O header")
    magic, cpu, subtype, kind, count, size, _, _ = struct.unpack("<8I", header)
    require((magic, cpu, kind) == (0xFEEDFACF, 0x0100000C, 2), "expected thin arm64 Mach-O executable")
    require(0 < count <= 4096 and 8 * count <= size <= 4 * 1024 * 1024, "invalid load command table size")
    commands = stream.read(size)
    require(len(commands) == size, "truncated load command table")
    offset = 0
    build = []
    for _ in range(count):
        require(offset + 8 <= size, "truncated load command")
        cmd, length = struct.unpack_from("<2I", commands, offset)
        require(length >= 8 and length % 8 == 0 and offset + length <= size, "invalid load command size")
        if cmd == 0x32:  # LC_BUILD_VERSION
            require(length >= 24, "truncated LC_BUILD_VERSION")
            platform, minimum, sdk, tools = struct.unpack_from("<4I", commands, offset + 8)
            require(length == 24 + 8 * tools and version(sdk) >= version(minimum), "invalid LC_BUILD_VERSION")
            build.append((platform, version(minimum), version(sdk)))
        elif cmd in {0x24, 0x25, 0x2F, 0x30}:  # LC_VERSION_MIN_* is ambiguous for this evidence contract.
            raise ValueError("unexpected legacy minimum-version load command")
        offset += length
    require(offset == size and len(build) == 1, "expected exactly one LC_BUILD_VERSION")
    platform, minimum, sdk = build[0]
    return {"architecture": "arm64", "cpu_subtype": subtype, "platform": platform,
            "minimum": minimum, "sdk": sdk}


def inspect_binary(path, expected_sha):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as stream:
        before = os.fstat(stream.fileno())
        require(stat.S_ISREG(before.st_mode), "binary path must be regular")
        identity = before.st_dev, before.st_ino
        mach = exec_commands(stream)
        stream.seek(0)
        sha = hashlib.sha256()
        while block := stream.read(1024 * 1024):
            sha.update(block)
        original = (*identity, before.st_size, before.st_mtime_ns, before.st_ctime_ns)
        for after in (os.fstat(stream.fileno()), path.lstat()):
            require((after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns, after.st_ctime_ns) == original,
                    "binary changed while checking")
        require(sha.hexdigest() == expected_sha, "binary differs from runner digest")
        return mach, identity


def verify(review, binaries):
    require(set(binaries) == set(LEGS), "expected all six distinct destination/configuration mappings")
    manifest = decode((review / "SHA256SUMS.json").read_bytes())

    def item(name):
        data = (review / name).read_bytes()
        expected = manifest[name]
        require(len(data) == expected["bytes"] and hashlib.sha256(data).hexdigest() == expected["sha256"],
                "receipt member hash or size mismatch: " + name)
        return data

    receipt = decode(item("receipt.json"))
    require((receipt["source"], receipt["tree"], receipt["lane"], receipt["variant"]) ==
            (SOURCE, TREE, "floor", "mobile"), "wrong reviewed floor runner identity or variant")
    require(receipt["status"] == "PASS_SCOPED_DIAGNOSTIC_ONLY" and receipt["host"] == "Darwin"
            and receipt["arch"] == "arm64" and re.match(r"Apple Swift version 6\.4\.2(?:\s|$)", receipt["swift"])
            and receipt["xcode"].startswith("Xcode 27.2\n"), "floor runner, toolchain or host did not pass")
    require(len(receipt["results"]) == 1, "unexpected result count")
    result = receipt["results"][0]
    require(result["case"] == CASE and result["status"] == "PASS_CROSS_LINK_AND_CURRENT_MAC_RUNTIME_ONLY"
            and result["source_recheck"] == "PASS" and receipt["requested_variants"] == ["mobile"], "floor lane not complete")
    stages = decode(item("stages.json"))
    exits = {stage["name"]: stage["exit"] for stage in stages}
    require(len(stages) == len(exits) and all(type(value) is int and value == 0 for value in exits.values()),
            "nonzero or duplicate stage")
    baseline = item(f"{CASE}-Package.resolved")
    baseline_pins = decode(item(f"{CASE}-pins.json"))
    require("swift-subprocess" not in baseline_pins and "swift-sqlite" not in baseline_pins
            and {"swift-nio", "swift-http-server", "async-http-client"} <= set(baseline_pins),
            "unexpected mobile dependency graph")
    required = {f"{CASE}-{action}" for action in ("manifest", "resolve", "graph")}
    required |= {f"{CASE}-{dest}-sdk" for dest in DESTINATIONS}
    required |= {f"{leg}-{action}" for leg in LEGS for action in ("build", "bin-path", "load-commands")}
    required |= {f"{leg}-execute" for leg in LEGS if leg.startswith(f"{CASE}-macos-")}
    require(required <= exits.keys(), "missing required stage")
    checked = {}
    identities = set()
    for leg, (triple, platform, minimum) in LEGS.items():
        binary = decode(item(f"{leg}-binary.json"))
        require(binary["triple"] == triple, "unexpected declared target triple: " + leg)
        require(item(f"{leg}-post-Package.resolved") == baseline, "lock bytes drift: " + leg)
        require(decode(item(f"{leg}-post-pins.json")) == baseline_pins, "checkout pins drift: " + leg)
        mach, identity = inspect_binary(Path(binaries[leg]), binary["sha256"])
        require(identity not in identities, "same binary file mapped twice")
        identities.add(identity)
        require(mach["platform"] == platform and mach["minimum"] == minimum, "wrong Mach-O platform or floor: " + leg)
        if platform == 1:
            observed = decode(item(f"{leg}-execute-cases.json"))
            require(len(observed["cases"]) == len(WITNESSES) and set(observed["cases"]) == WITNESSES and
                    observed["terminal"] == "FLOOR_PROBE_PASS cases=14", "incorrect current-Mac witnesses: " + leg)
        checked[leg] = mach | {"sha256": binary["sha256"]}
    return {"status": "PASS_FLOOR_RECEIPTS_ONLY", "source": SOURCE, "tree": TREE,
            "lock_sha256": hashlib.sha256(baseline).hexdigest(), "legs": checked}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--review", type=Path, required=True, help="exact operator-selected FloorProbe review directory")
    parser.add_argument("--binaries", type=Path, required=True, help="private JSON mapping of six leg IDs to binary paths")
    args = parser.parse_args()
    try:
        result = verify(args.review, decode(args.binaries.read_bytes()))
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"HOLD: {error}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
