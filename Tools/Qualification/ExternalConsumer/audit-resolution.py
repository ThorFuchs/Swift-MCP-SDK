#!/usr/bin/env python3
"""Check resolved identities, clean checkouts and source-bound fixture bytes."""
import json
from pathlib import Path
from candidate_identity import SDK_URL, candidate_files, check_copy, digest, git, pins, require, revision

root = Path(__file__).resolve().parent
receipt = json.loads((root / 'ExpectedCandidate.json').read_text())
selected = revision(receipt['sdk_revision'])
expected_bytes = (root / 'ExpectedRootPins.json').read_bytes()
require(receipt['schema'] == 1 and digest(expected_bytes) == receipt['root_lock_sha256'], 'Root lock identity mismatch')
baseline = pins(expected_bytes)
actual_bytes = (root / 'Package.resolved').read_bytes()
resolved = pins(actual_bytes)
require(len(baseline) == receipt['root_pin_count'], 'Pin inventory mismatch')
sdk = resolved.get('swift-mcp-sdk')
require(sdk is not None and sdk['location'] == SDK_URL and sdk['state'] == {'revision': selected}, 'SDK pin mismatch')
extra = sorted(set(resolved) - set(baseline) - {'swift-mcp-sdk'})
drift = sorted(name for name in set(resolved) & set(baseline) if resolved[name] != baseline[name])
missing = sorted(set(baseline) - set(resolved))
require(not extra and not drift, f'Unexpected or changed dependencies: extra={extra}, drift={drift}')
checkout_root = root / '.build/checkouts'
require(checkout_root.is_dir(), 'No resolved checkout directory: a seeded lock is not resolution evidence')
checkouts = {p.name.casefold(): p for p in checkout_root.iterdir() if p.is_dir()}
require(len(checkouts) == sum(p.is_dir() for p in checkout_root.iterdir()), 'Ambiguous checkout names')
for name, pin in resolved.items():
    checkout = checkouts.get(name.casefold())
    require(checkout is not None, 'Missing resolved checkout: ' + name)
    require(git(checkout, 'rev-parse', 'HEAD').decode().strip() == pin['state']['revision']
            and not git(checkout, 'status', '--porcelain', '--untracked-files=all'),
            'Checkout mismatch or dirty: ' + name)
# Do not trust the preparation receipt alone: reconstruct from the actual
# immutable SDK checkout and verify every copied source and the patched manifest.
files, reconstructed = candidate_files(checkouts['swift-mcp-sdk'], selected, expected_bytes)
require(receipt == reconstructed, 'Candidate receipt differs from selected SDK tree')
check_copy(root, files, receipt)
print(json.dumps({'status': 'MATCHED_RESOLVED_IDENTITIES_AND_CHECKOUTS', 'sdk_revision': selected,
    'sdk_tree': receipt['sdk_tree'], 'root_lock_sha256': digest(expected_bytes),
    'consumer_lock_sha256': digest(actual_bytes), 'fixture_files': receipt['fixture_files'],
    'resolved_root_dependencies': len(set(resolved) & set(baseline)),
    'root_dependencies_not_in_consumer_lock': missing,
    'unexpected_dependencies': extra, 'changed_dependencies': drift}, indent=2, sort_keys=True))
