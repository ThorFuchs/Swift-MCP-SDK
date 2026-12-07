#!/usr/bin/env python3
"""Prepare an isolated package using the unchanged inherited protocol tests.

This never runs tests or removes a workspace. The destination must not exist.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
PREFIX = 'Tests/MCPProtocolTests/'
SCHEMA = 'Sources/MCPProtocol/Resources/schema.json'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path, help='new, empty-to-be-created directory')
    args = parser.parse_args()
    destination = args.destination.resolve()
    if destination.exists():
        parser.error('destination already exists; choose a new directory')
    source = json.loads((ROOT / 'Docs/Migration/FirstIntegration/source-conservation.json').read_bytes())
    records = [r for r in source['records'] if r['destination'].startswith(PREFIX) or r['destination'] == SCHEMA]
    if not records or not any(r['destination'] == SCHEMA for r in records):
        raise ValueError('incomplete protocol test or schema inventory')
    for record in records:
        name = PurePosixPath(record['destination'])
        if name.is_absolute() or '..' in name.parts or record['mode'] != '100644':
            raise ValueError('unsupported source path or mode: ' + str(name))
        data = (ROOT / str(name)).read_bytes()
        if len(data) != record['bytes'] or hashlib.sha256(data).hexdigest() != record['sha256']:
            raise ValueError('source differs from conservation record: ' + str(name))
    lock = (ROOT / 'Package.resolved').read_bytes()
    resolution = json.loads((ROOT / 'Docs/Migration/FirstIntegration/development-resolution.json').read_bytes())
    if hashlib.sha256(lock).hexdigest() != resolution['lock_sha256']:
        raise ValueError('SDK lock differs from the documented development resolution')
    destination.mkdir(parents=True, exist_ok=False)
    for record in records:
        name = record['destination']
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, target)
        copied = target.read_bytes()
        if len(copied) != record['bytes'] or hashlib.sha256(copied).hexdigest() != record['sha256']:
            raise ValueError('copied file differs from conservation record: ' + name)
    (destination / 'Package.resolved').write_bytes(lock)
    sdk_path = json.dumps(str(ROOT), ensure_ascii=False)
    manifest = '''// swift-tools-version: 6.4
import PackageDescription
let package = Package(
    name: "SDKProtocolEvidenceProbe",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "Swift-MCP-SDK", path: SDK_PATH),
        .package(url: "https://github.com/ThorFuchs/Swift-JSON.git", from: "1.9.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"5.0.0"),
    ],
    targets: [.testTarget(name: "MCPProtocolTests", dependencies: [
        .product(name: "MCPProtocol", package: "Swift-MCP-SDK"),
        .product(name: "JSON", package: "swift-json"),
        .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux]))
    ], exclude: ["TEST_PLAN.md"], resources: [.copy("Resources")])],
    swiftLanguageModes: [.v6]
)
'''.replace('SDK_PATH', sdk_path)
    (destination / 'Package.swift').write_text(manifest)
    print(f'Prepared {len(records)} verified inherited test/schema files in {destination}')
    print('Run explicitly from that directory: swift test --disable-prefetching --skip-update --jobs 2')
    print('This isolated consumer does not establish a full integrated root-test pass.')
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError) as error:
        print('FAIL: ' + str(error), file=sys.stderr)
        raise SystemExit(1)
