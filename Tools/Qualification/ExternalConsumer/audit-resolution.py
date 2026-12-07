#!/usr/bin/env python3
"""Reject SDK identity mismatch, unexpected packages and root dependency drift."""
import hashlib
import json
import subprocess
from pathlib import Path

if not __debug__: raise SystemExit('do not disable verification assertions')
root=Path(__file__).resolve().parent
expected_bytes=(root/'ExpectedRootPins.json').read_bytes()
assert hashlib.sha256(expected_bytes).hexdigest() == '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16', 'Root lock identity mismatch'
expected=json.loads(expected_bytes); actual=json.loads((root/'Package.resolved').read_text())
assert expected['version']==3 and actual['version']==3
baseline={p['identity']:p for p in expected['pins']};resolved={p['identity']:p for p in actual['pins']}
assert len(baseline)==len(expected['pins'])==27 and len(resolved)==len(actual['pins'])
sdk=resolved.get('swift-mcp-sdk')
assert sdk and sdk['location']=='https://github.com/ThorFuchs/Swift-MCP-SDK.git'
assert sdk['state']=={'revision':'07317eece78f15de8556014744905e3261329338'}
extra=sorted(set(resolved)-set(baseline)-{'swift-mcp-sdk'})
drift=sorted(name for name in set(resolved)&set(baseline) if resolved[name]['location']!=baseline[name]['location'] or resolved[name]['state']!=baseline[name]['state'])
missing=sorted(set(baseline)-set(resolved))
assert not extra and not drift, f'Unexpected or changed dependencies: extra={extra}, drift={drift}'
checkout_root=root/'.build/checkouts'
assert checkout_root.is_dir(), 'No resolved checkout directory: a seeded lock is not resolution evidence'
checkouts={p.name.casefold():p for p in checkout_root.iterdir() if p.is_dir()}
assert len(checkouts)==sum(p.is_dir() for p in checkout_root.iterdir()), 'Ambiguous checkout names'
for name,pin in resolved.items():
    checkout=checkouts.get(name.casefold())
    assert checkout is not None, f'Missing resolved checkout: {name}'
    def git(*args): return subprocess.check_output(['git','-C',str(checkout),*args],text=True).strip()
    assert git('rev-parse','HEAD')==pin['state']['revision'] and not git('status','--porcelain'), f'Checkout mismatch or dirty: {name}'
print(json.dumps({'status':'MATCHED_RESOLVED_IDENTITIES_AND_CHECKOUTS','sdk_revision':sdk['state']['revision'],
 'root_lock_sha256':hashlib.sha256(expected_bytes).hexdigest(),'consumer_lock_sha256':hashlib.sha256((root/'Package.resolved').read_bytes()).hexdigest(),
 'resolved_root_dependencies':len(set(resolved)&set(baseline)),'root_dependencies_not_in_consumer_lock':missing,
 'unexpected_dependencies':extra,'changed_dependencies':drift},indent=2,sort_keys=True))
