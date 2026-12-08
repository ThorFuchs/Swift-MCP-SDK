#!/usr/bin/env python3
"""Review draft: audit the full SwiftPM lock, source identities and checkouts."""
import json, pathlib, subprocess, sys
if not __debug__: raise SystemExit('verification requires Python assertions')
if len(sys.argv) != 3: raise SystemExit('usage: audit.py SDK SCRATCH')
sdk, scratch = map(pathlib.Path, sys.argv[1:])
lock = json.loads((sdk / 'Package.resolved').read_text())
state = json.loads((scratch / 'workspace-state.json').read_text())
assert lock['version'] == 3 and len(lock['pins']) == 27
pins = {x['identity']: x for x in lock['pins']}
deps = {x['packageRef']['identity']: x for x in state['object']['dependencies']}
assert len(pins) == len(deps) == 27 and pins.keys() == deps.keys(), 'dependency inventory mismatch'
for name, pin in sorted(pins.items()):
    dep = deps[name]
    assert dep['packageRef']['kind'] == pin['kind'] == 'remoteSourceControl', name
    assert dep['packageRef']['location'] == pin['location'], f'source mismatch: {name}'
    assert dep['state']['checkoutState']['revision'] == pin['state']['revision'], f'state mismatch: {name}'
    path = (scratch / 'checkouts' / dep['subpath']).resolve(strict=True)
    assert path.is_relative_to((scratch / 'checkouts').resolve()), f'invalid checkout path: {name}'
    def git(*args): return subprocess.check_output(['git', '-C', str(path), *args], text=True).strip()
    assert git('rev-parse', 'HEAD') == pin['state']['revision'], f'revision mismatch: {name}'
    assert not git('status', '--porcelain', '--untracked-files=all'), f'dirty checkout: {name}'
    print(name, pin['state']['revision'], pin['location'], 'clean')
print('27 source identities, checkout revisions and worktrees verified')
