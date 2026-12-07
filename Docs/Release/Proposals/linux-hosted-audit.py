#!/usr/bin/env python3
"""Review draft: compare each resolved package's exact checkout revision and state."""
import json
import pathlib
import subprocess

if not __debug__:
    raise SystemExit('verification requires Python assertions')

lock = json.loads(pathlib.Path('/workspace/Package.resolved').read_text())
assert lock['version'] == 3 and len(lock['pins']) == 27
root = pathlib.Path('/scratch/checkouts')
checkouts = {}
for path in root.iterdir():
    if path.is_dir():
        key = path.name.casefold()
        assert key not in checkouts, f'ambiguous checkout: {key}'
        checkouts[key] = path
assert len(checkouts) == 27, f'unexpected checkout count: {len(checkouts)}'
for pin in lock['pins']:
    path = checkouts[pin['identity'].casefold()]
    def git(*args):
        return subprocess.check_output(['git', '-C', str(path), *args], text=True).strip()
    assert git('rev-parse', 'HEAD') == pin['state']['revision'], f'revision mismatch: {pin["identity"]}'
    assert not git('status', '--porcelain', '--untracked-files=all'), f'dirty checkout: {pin["identity"]}'
    print(f'{pin["identity"]} {pin["state"]["revision"]} clean')
print('27 checkout revisions and worktrees verified')
