#!/usr/bin/env python3
"""Copy exact tracked fixture bytes outside the selected SDK checkout; seed, not prove, its lock."""
import argparse
import json
import tempfile
from pathlib import Path
from candidate_identity import SDK_URL, candidate_files, require

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--sdk-revision', required=True)
parser.add_argument('--root-lock', type=Path, required=True)
parser.add_argument('--parent', type=Path, default=Path(tempfile.gettempdir()))
args = parser.parse_args()
template = Path(__file__).resolve().parent
sdk = template.parents[2]
root_lock = args.root_lock.resolve()
require(root_lock == sdk / 'Package.resolved', 'Select the SDK checkout root lock')
lock_bytes = root_lock.read_bytes()
files, receipt = candidate_files(sdk, args.sdk_revision, lock_bytes)
parent = args.parent.resolve()
require(parent.is_dir() and not parent.is_relative_to(sdk), 'Consumer must be outside SDK checkout')
dest = Path(tempfile.mkdtemp(prefix='swift-mcp-rc1-consumer-', dir=parent))
for name, data in files.items():
    path = dest / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
(dest / 'ExpectedRootPins.json').write_bytes(lock_bytes)
(dest / 'ExpectedCandidate.json').write_text(json.dumps(receipt, sort_keys=True, indent=2) + '\n')
lock = json.loads(lock_bytes)
lock['pins'].append({'identity': 'swift-mcp-sdk', 'kind': 'remoteSourceControl',
                     'location': SDK_URL, 'state': {'revision': receipt['sdk_revision']}})
lock['pins'].sort(key=lambda p: p['identity'])
(dest / 'Package.resolved').write_text(json.dumps(lock, indent=2, sort_keys=True) + '\n')
print(json.dumps({'consumer_directory': str(dest), **receipt, 'status': 'SEEDED_NOT_RESOLVED'}, indent=2, sort_keys=True))
