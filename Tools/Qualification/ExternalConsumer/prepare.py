#!/usr/bin/env python3
"""Copy the pinned development consumer outside the SDK and seed, not prove, its lock."""
import argparse
import hashlib
import json
import shutil
import tempfile
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--root-lock',type=Path,required=True)
parser.add_argument('--parent',type=Path,default=Path('/private/tmp'))
args = parser.parse_args()
if not __debug__: raise SystemExit('do not disable verification assertions')
template = Path(__file__).resolve().parent
root_lock = args.root_lock.resolve()
lock_bytes = root_lock.read_bytes(); assert hashlib.sha256(lock_bytes).hexdigest() == '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
lock = json.loads(lock_bytes)
assert lock['version'] == 3 and len(lock['pins']) == 27
assert all(p['identity'] != 'swift-mcp-sdk' for p in lock['pins'])
parent = args.parent.resolve(); assert parent.is_dir() and not parent.is_relative_to(template.parents[2])
dest = Path(tempfile.mkdtemp(prefix='swift-mcp-rc1-consumer-',dir=parent))
for name in ('Package.swift','Sources','audit-resolution.py','verify-raw-stdio.py','verify-https-oauth.py'):
    source=template/name
    if source.is_dir(): shutil.copytree(source,dest/name)
    else: shutil.copy2(source,dest/name)
(dest/'ExpectedRootPins.json').write_bytes(lock_bytes)
lock['pins'].append({'identity':'swift-mcp-sdk','kind':'remoteSourceControl',
    'location':'https://github.com/ThorFuchs/Swift-MCP-SDK.git',
    'state':{'revision':'07317eece78f15de8556014744905e3261329338'}})
lock['pins'].sort(key=lambda p:p['identity'])
(dest/'Package.resolved').write_text(json.dumps(lock,indent=2,sort_keys=True)+'\n')
print(json.dumps({'consumer_directory':str(dest),'root_lock_sha256':hashlib.sha256(lock_bytes).hexdigest(),
    'sdk_revision':'07317eece78f15de8556014744905e3261329338',
    'status':'SEEDED_NOT_RESOLVED'},indent=2,sort_keys=True))
