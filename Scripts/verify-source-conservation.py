#!/usr/bin/env python3
"""Check conserved donor Git blobs and the evaluated integrated target inventory."""
import argparse
import collections
import hashlib
import json
import stat
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CONSERVATION_COMMIT = '75772b8a344be8eef045fa9b15948d2629b18654'

def git(*args, input=None):
    return subprocess.check_output(['git', '-C', str(ROOT), *args], input=input)

def check(commit, manifest_dump, current_commit):
    record = json.loads((ROOT / 'Docs/Migration/FirstIntegration/source-conservation.json').read_bytes())
    if record['schema'] != 'rc1-development-source-conservation-v1':
        raise ValueError('unexpected source-conservation schema')
    tree = {}
    for item in git('ls-tree', '-r', '-z', '--full-tree', commit).split(b'\0'):
        if item:
            info, path = item.split(b'\t', 1)
            mode, kind, blob = info.decode().split()
            tree[path.decode()] = (mode, kind, blob)
    rows = record['records']
    if len({x['destination'] for x in rows}) != len(rows):
        raise ValueError('duplicate destination')
    for x in rows:
        if tree.get(x['destination']) != (x['mode'], 'blob', x['origin_blob']):
            raise ValueError('Git identity or mode differs: ' + x['destination'])
    payload = ''.join(x['origin_blob'] + '\n' for x in rows).encode()
    output = git('cat-file', '--batch', input=payload)
    pos = 0
    for x in rows:
        end = output.index(b'\n', pos)
        blob, kind, size = output[pos:end].decode().split()
        size = int(size); pos = end + 1
        data = output[pos:pos + size]; pos += size
        if output[pos:pos + 1] != b'\n':
            raise ValueError('invalid Git batch output')
        pos += 1
        if (blob != x['origin_blob'] or kind != 'blob' or size != x['bytes']
                or hashlib.sha256(data).hexdigest() != x['sha256']):
            raise ValueError('content or SHA-256 differs: ' + x['destination'])
    if pos != len(output):
        raise ValueError('unexpected Git batch output')
    result = {'conservation_commit': commit, 'records': len(rows),
              'dispositions': dict(collections.Counter(x['disposition'] for x in rows)),
              'excluded_donor_paths': len(record['excluded_records'])}
    current_commit = git('rev-parse', '--verify', current_commit + '^{commit}').decode().strip()
    current_tree = {}
    for item in git('ls-tree', '-r', '-z', '--full-tree', current_commit).split(b'\0'):
        if item:
            info, path = item.split(b'\t', 1)
            mode, kind, blob = info.decode().split()
            current_tree[path.decode()] = (mode, kind, blob)
    adaptation_file = ROOT / 'Docs/Migration/FirstIntegration/compatibility-adaptations.json'
    adaptations = json.loads(adaptation_file.read_bytes())['adaptations'] if adaptation_file.exists() else []
    adapted = {x['path']: x for x in adaptations}
    if len(adapted) != len(adaptations):
        raise ValueError('duplicate adaptation path')
    relevant = [x for x in rows if x['disposition'] in {'SOURCE', 'TEST', 'REFERENCE'}]
    if set(adapted) - {x['destination'] for x in relevant}:
        raise ValueError('adaptation has no conserved source')
    for x in relevant:
        path = x['destination']
        change = adapted.get(path)
        if change and change['base_blob'] != x['origin_blob']:
            raise ValueError('adaptation base differs: ' + path)
        expected_blob = change['adapted_blob'] if change else x['origin_blob']
        expected_sha = change['adapted_sha256'] if change else x['sha256']
        if current_tree.get(path) != (x['mode'], 'blob', expected_blob):
            raise ValueError('current Git identity or mode differs: ' + path)
        current = ROOT / path
        info = current.lstat()
        if not stat.S_ISREG(info.st_mode) or ('100755' if info.st_mode & 0o111 else '100644') != x['mode']:
            raise ValueError('current file type or mode differs: ' + path)
        if hashlib.sha256(current.read_bytes()).hexdigest() != expected_sha:
            raise ValueError('current file SHA-256 differs: ' + path)
    result.update(current_commit=current_commit, current_source_test_reference_records=len(relevant),
                  documented_adaptations=len(adapted))
    if manifest_dump:
        actual = json.loads(Path(manifest_dump).read_bytes())
        target_map = json.loads((ROOT / 'Docs/Migration/Audit/target-map.json').read_bytes())
        expected_sources = {x['name'] for x in target_map['targets']}
        expected_tests = {x['name'] for x in target_map['tests']}
        expected_products = {x['public_product'] for x in target_map['targets'] if x['public_product']}
        sources = {x['name'] for x in actual['targets'] if x['type'] == 'regular'}
        tests = {x['name'] for x in actual['targets'] if x['type'] == 'test'}
        products = {x['name'] for x in actual['products']}
        # Preserve the donor inventory while allowing the separately admitted
        # session product only when its matching source and test targets exist.
        dev_sources = sources - expected_sources
        dev_tests = tests - expected_tests
        dev_products = products - expected_products
        allowed_development = (dev_sources, dev_tests, dev_products) in (
            (set(), set(), set()),
            ({'MCPInProcess'}, {'MCPInProcessTests'}, set()),
            ({'MCPInProcess'}, {'MCPInProcessTests'}, {'MCPInProcess'}),
        )
        if (not expected_sources.issubset(sources) or not expected_tests.issubset(tests)
                or not expected_products.issubset(products) or not allowed_development):
            raise ValueError('evaluated product or target inventory differs from the donor map and admitted development states')
        if dev_products and next(x for x in actual['products'] if x['name'] == 'MCPInProcess')['targets'] != ['MCPInProcess']:
            raise ValueError('in-process product target differs from the admitted contract')
        result['inprocess_public_development'] = bool(dev_products)
        if any('Swift-MCP-Server.git' in json.dumps(x) for x in actual['dependencies']):
            raise ValueError('root graph still depends on the Core donor package')
        result.update(products=len(products), source_targets=len(sources), test_targets=len(tests))
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--commit', default=CONSERVATION_COMMIT)
    parser.add_argument('--manifest-dump', help='JSON from swift package dump-package')
    parser.add_argument('--current-commit', default='HEAD', help='commit whose current source tree is checked')
    args = parser.parse_args()
    try:
        print(json.dumps(check(args.commit, args.manifest_dump, args.current_commit), indent=2, sort_keys=True))
        return 0
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        print('FAIL: ' + str(error), file=sys.stderr)
        return 1

if __name__ == '__main__':
    raise SystemExit(main())
