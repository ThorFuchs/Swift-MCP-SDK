"""Synthetic static FloorProbe receipt controls."""

import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest


FILE = Path(__file__).with_name("check-floor-receipts.py")
SPEC = importlib.util.spec_from_file_location("floor_receipts", FILE)
floor = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(floor)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def mach(platform, minimum, cpu=0x0100000C, commands=1):
    load = struct.pack("<6I", 0x32, 24, platform, minimum[0] << 16, 27 << 16, 0)
    return struct.pack("<8I", 0xFEEDFACF, cpu, 0, 2, commands, len(load) * commands, 0, 0) + load * commands


class Controls(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.manifest = {}
        self.binaries = {}
        self.stages = {f"{floor.CASE}-{stage}" for stage in ("manifest", "resolve", "graph")}
        self.stages.update(f"{floor.CASE}-{dest}-sdk" for dest in floor.DESTINATIONS)
        self.pins = {"swift-nio": {}, "swift-http-server": {}, "async-http-client": {}}
        self.put("receipt.json", {
            "source": floor.SOURCE, "tree": floor.TREE, "lane": "floor", "variant": "mobile",
            "host": "Darwin", "arch": "arm64", "swift": "Apple Swift version 6.4.2",
            "xcode": "Xcode 27.2\nBuild 27B52", "status": "PASS_SCOPED_DIAGNOSTIC_ONLY",
            "requested_variants": ["mobile"], "results": [{
                "case": floor.CASE, "status": "PASS_CROSS_LINK_AND_CURRENT_MAC_RUNTIME_ONLY",
                "source_recheck": "PASS",
            }],
        })
        self.put(f"{floor.CASE}-Package.resolved", {"pins": []})
        self.put(f"{floor.CASE}-pins.json", self.pins)
        for leg, (triple, platform, minimum) in floor.LEGS.items():
            self.binary(leg, triple, mach(platform, minimum))
            self.put(f"{leg}-post-Package.resolved", {"pins": []})
            self.put(f"{leg}-post-pins.json", self.pins)
            self.stages.update(f"{leg}-{stage}" for stage in ("build", "bin-path", "load-commands"))
            if platform == 1:
                self.stages.add(f"{leg}-execute")
                self.put(f"{leg}-execute-cases.json", {
                    "terminal": "FLOOR_PROBE_PASS cases=14", "cases": sorted(floor.WITNESSES),
                })
        self.leg = "floor-mobile-ios-device-release"

    def put(self, name, value):
        data = json.dumps(value, sort_keys=True).encode()
        (self.root / name).write_bytes(data)
        self.manifest[name] = {"bytes": len(data), "sha256": sha(data)}

    def binary(self, leg, triple, value):
        dest = self.root / leg
        dest.write_bytes(value)
        self.binaries[leg] = str(dest)
        self.put(f"{leg}-binary.json", {"sha256": sha(value), "triple": triple})

    def verify(self, extras=()):
        self.put("stages.json", [{"name": name, "exit": 0} for name in sorted(self.stages)] + list(extras))
        (self.root / "SHA256SUMS.json").write_text(json.dumps(self.manifest))
        return floor.verify(self.root, self.binaries)

    def test_six_exact_legs_and_current_mac_receipts(self):
        result = self.verify()
        self.assertEqual(result["status"], "PASS_FLOOR_RECEIPTS_ONLY")
        self.assertEqual(set(result["legs"]), set(floor.LEGS))

    def test_wrong_platform(self):
        triple, _, minimum = floor.LEGS[self.leg]
        self.binary(self.leg, triple, mach(7, minimum))
        with self.assertRaisesRegex(ValueError, "platform or floor"):
            self.verify()

    def test_wrong_floor(self):
        triple, platform, _ = floor.LEGS[self.leg]
        self.binary(self.leg, triple, mach(platform, (26, 0, 0)))
        with self.assertRaisesRegex(ValueError, "platform or floor"):
            self.verify()

    def test_wrong_architecture(self):
        triple, platform, minimum = floor.LEGS[self.leg]
        self.binary(self.leg, triple, mach(platform, minimum, cpu=0x01000007))
        with self.assertRaisesRegex(ValueError, "arm64"):
            self.verify()

    def test_duplicate_build_version(self):
        triple, platform, minimum = floor.LEGS[self.leg]
        self.binary(self.leg, triple, mach(platform, minimum, commands=2))
        with self.assertRaisesRegex(ValueError, "exactly one"):
            self.verify()

    def test_missing_leg_and_nonzero_stage(self):
        self.stages.remove(f"{self.leg}-build")
        with self.assertRaisesRegex(ValueError, "missing required stage"):
            self.verify()
        with self.assertRaisesRegex(ValueError, "nonzero"):
            self.verify([{"name": f"{self.leg}-build", "exit": 1}])

    def test_duplicate_stage(self):
        with self.assertRaisesRegex(ValueError, "duplicate stage"):
            self.verify([{"name": f"{self.leg}-build", "exit": 0}])

    def test_lock_byte_drift_with_unchanged_pins(self):
        self.put(f"{self.leg}-post-Package.resolved", {"pins": [], "originHash": "altered"})
        with self.assertRaisesRegex(ValueError, "lock bytes drift"):
            self.verify()

    def test_duplicate_marker(self):
        leg = "floor-mobile-macos-debug"
        self.put(f"{leg}-execute-cases.json", {"terminal": "FLOOR_PROBE_PASS cases=14",
                 "cases": sorted(floor.WITNESSES)[:-1] + ["budget_failure"]})
        with self.assertRaisesRegex(ValueError, "current-Mac witnesses"):
            self.verify()

    def test_receipt_digest_and_binary_binding(self):
        binary = Path(self.binaries[self.leg])
        binary.write_bytes(binary.read_bytes() + b"changed")
        with self.assertRaisesRegex(ValueError, "runner digest"):
            self.verify()
        (self.root / f"{self.leg}-binary.json").write_bytes(b"{}")
        with self.assertRaisesRegex(ValueError, "receipt member hash"):
            self.verify()


if __name__ == "__main__":
    unittest.main(verbosity=2)
