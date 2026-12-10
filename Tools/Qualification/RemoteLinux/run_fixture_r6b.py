#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""P05-R6B: isolated native fixture build, exact root-pin audit and 29-function gate.

Read-only preflight by default. --execute creates a new run directory; it cannot
mutate historical receipts, either original fixture lock or the clean SDK source.
Actual Swift 6.4.2 execution and independent review remain operator-owned.
"""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys

ROOT = Path('/workspaces')
SDK = ROOT / 'rc1-p05-source-r6a-fixtures'
OLD_SDK = ROOT / 'rc1-p05-source-r1'
RUNS = {n: ROOT / f'rc1-p05-native-{n:03d}' for n in (3, 4, 5, 6, 7)}
DRIVERS = {n: ROOT / f'rc1-p05-native-{n:03d}.driver.log' for n in RUNS}
HERE = Path(__file__).resolve().parent
SDK_HEAD = '7e087b918e045e8dbe87795c704ca7ae89b0b914'
SDK_TREE = 'e4d6b39a625ab39636cfa7b5d317327c96fdff67'
OLD_HEAD = '96cde36b1651e0205c260b6ac3cde08ec195bff4'
OLD_TREE = 'fd0b0cf04cc1499b99aba378425ce809550ea389'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
HERE_HELPERS = {
    'rc1_diagnostic.py': 'ea792924b1c690c382795470fc9c9f7f7efdded3',
    'qualification_support.py': '21ae112630b5e62d041b0c65a3f556742c32d3fb',
    'run_loopback_bearer_warm.py': '32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a',
    'run_integrated_checkpoint_warm_r5.py': '99c7ff15aa5ee414ef8611f97214175c80814317',
    'run_integrated_checkpoint.py': 'ddf633d346a6bbe2e69dda60cdb46515b83e6f95',
    'p05_fixture_classifier.py': '8fcbd1f9aa68093a6cebffce84facfcd9106d792',
}
# Frozen input blobs at R6-A (the unmodified staged source of truth).
PACKAGES = {
    'fixture': {'path': 'Tools/StdioFixture', 'executable': 'StdioFixture',
                'manifest_blob': 'a7c353a2230c1b25f67f37ecede12f82b609c5c6',
                'lock_blob': 'd901cc83927af33ca876e57b791539b2c5dc132b',
                'old_rel': '../..', 'env': 'MCP_STDIO_FIXTURE'},
    'example': {'path': 'Examples/StdioServer', 'executable': 'ExampleStdioServer',
                'manifest_blob': '6429feb93709601ee4fdb9b3ee50c46827614b8e',
                'lock_blob': '82de1f545b70c780b4c66aa9ea301d35243f3fdc',
                'old_rel': '../../', 'env': 'MCP_EXAMPLE_STDIO'},
}
# Source-owned, separately tracked Git symlink required by ExampleSupport.
# Staging materializes the exact tracked target bytes as a regular Swift file.
# All other source symlinks remain forbidden.
LINKED_SOURCES = {
    'Examples/StdioServer/Sources/ExampleSupport/ExampleCatalog.swift': {
        'link_text': '../../../Shared/ExampleCatalog.swift',
        'link_blob': 'ea227b1e376976dba25063029a19d2669f967cf1',
        'target': 'Examples/Shared/ExampleCatalog.swift',
        'target_blob': '06e2a7927d2cf52c9ccab9883ff59cd0917e59c2',
    },
}
HISTORICAL = {
    'summary.json': '13a11c970f801a2a0e5ed84105c5eb0c6e9e2e0a859a5effb175f38cd047effa',
    'preflight.json': '416f095c35a8d8ecacea48e050446e5c0cc8e26941c38f60dcf9f18465748d91',
    'debug-discovery.stdout': 'f0b21c4b9b1295933a9ef47f72d186416e3c470dc94a7afdb55d0d19efac8e2c',
    'debug-full.json': '8e10b54c8e91ab4fe8c02a40893edfd2a932d6e3670633daf77e64f576118ae8',
    'debug-full.stdout': 'a2c7a8ab12c02997411cfe5e4978845a4e0587632cbd9d9df486b4d9214bc4bd',
    'debug-full.stderr': 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
}
DRIVER007 = 'f1fede295fcb1a3a1ae232e063c3bb9918143fb1c6116af13df3c06a7b573ecc'
PRIOR007_HEAD = '37feb1269b5841c0e22bd228baa2f912f1359b05'
PRIOR007_TREE = '479096130f854418a95e43d34efe5159c9dad4f1'
GUARD = 4 * (1024 ** 3)
ENTRY = 16 * (1024 ** 3)
_stop = False


def note_signal(*_):
    global _stop
    _stop = True


def require(ok, why):
    if not ok:
        raise RuntimeError(why)


def gitblob(data):
    return hashlib.sha1(b'blob ' + str(len(data)).encode('ascii') + b'\0' + data).hexdigest()


def sha256(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def read_json(path):
    def unique(pairs):
        d = {}
        for k, v in pairs:
            require(k not in d, 'duplicate JSON key: ' + k)
            d[k] = v
        return d
    require(path.is_file() and not path.is_symlink(), 'invalid JSON file: ' + str(path))
    return json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique)


def pinned(lock):
    require(lock['version'] == 3 and isinstance(lock['pins'], list), 'bad SwiftPM lock format')
    rows = lock['pins']
    values = {}
    for p in rows:
        name = p['identity']
        require(name not in values and p['kind'] == 'remoteSourceControl', 'duplicate/nonremote pin')
        require(set(p['state']) == {'version', 'revision'}, 'unexpected pin state')
        require(isinstance(p['location'], str) and p['state']['version'] and p['state']['revision'], 'incomplete pin')
        values[name] = p
    return values


def compare_staged_lock(root_lock, staged):
    a, b = pinned(root_lock), pinned(staged)
    require(len(a) == len(b) == 27 and a == b, 'fixture staged pin set differs from immutable root 27')
    # SwiftPM v3 originHash may be recomputed for the staged manifest. Other lock
    # fields are not permitted to differ, and every remote pin must be identical.
    require(set(staged) == set(root_lock) == {'originHash', 'pins', 'version'}, 'unexpected lock fields')
    require(isinstance(staged['originHash'], str) and len(staged['originHash']) == 64 and
            re.fullmatch('[0-9a-f]{64}', staged['originHash']), 'invalid staged origin hash')
    return 'IDENTICAL_27_REMOTE_PINS'


def staged_manifest(original, old_rel, sdk):
    needle = '.package(name: "Swift-MCP-SDK", path: "' + old_rel + '")'
    require(original.count(needle) == 1, 'staged manifest missing exact SDK path anchor')
    require(str(sdk).startswith('/workspaces/') and sdk.name == 'rc1-p05-source-r6a-fixtures',
            'unreviewed SDK staging path')
    replacement = '.package(name: "Swift-MCP-SDK", path: "' + str(sdk) + '")'
    return original.replace(needle, replacement)


def local_sdk_identity(sdk):
    # SwiftPM's filesystem package identity and workspace packageRef.name
    # are derived from the canonical checkout basename, not Package(name:).
    name = sdk.name
    require(name.isascii() and name and not name.lower().endswith('.git') and
            all(c.isalnum() or c in '-_' for c in name),
            'unsupported local SDK checkout basename')
    return name.lower()


def validate_local_workspace_entry(ref, sdk):
    local_id = local_sdk_identity(sdk)
    require(set(ref) == {'identity', 'kind', 'location', 'name'},
            'unexpected local workspace entry fields')
    location = Path(ref['location'])
    require(ref['kind'] == 'fileSystem' and ref['identity'] == local_id and
            ref['name'] == sdk.name and ref['location'] == str(sdk) and
            location.is_absolute() and location.resolve(strict=True) == sdk,
            'unexpected local workspace entry')


def source_staging_bytes(sdk, entry, head_blob, linked_sources=LINKED_SOURCES):
    """Prove exact tracked source/link and materialize an explicitly authorized link."""
    require(entry.is_absolute() and entry.is_relative_to(sdk),
            'source is outside SDK checkout')
    rel = entry.relative_to(sdk)
    allowed_manifest = rel in (Path('Tools/StdioFixture/Package.swift'),
                               Path('Examples/StdioServer/Package.swift'))
    allowed_source = rel.suffix == '.swift' and rel.parts and rel.parts[0] in ('Tools', 'Examples') and 'Sources' in rel.parts
    require('..' not in rel.parts and (allowed_manifest or allowed_source),
            'unreviewed staged source path')
    identity = rel.as_posix()
    if entry.is_symlink():
        plan = linked_sources.get(identity)
        require(plan is not None, 'unapproved staged source symlink: ' + identity)
        text = os.readlink(entry)
        require(text == plan['link_text'] and
                gitblob(os.fsencode(text)) == plan['link_blob'] and
                head_blob(identity) == plan['link_blob'],
                'linked source text/commit identity mismatch')
        target = sdk / plan['target']
        require(target.is_file() and not target.is_symlink() and
                target.resolve(strict=True) == target and
                entry.resolve(strict=True) == target,
                'linked source destination is not the exact tracked file')
        data = target.read_bytes()
        require(gitblob(data) == plan['target_blob'] and
                head_blob(plan['target']) == plan['target_blob'],
                'linked source target content/commit mismatch')
        return data
    require(identity not in linked_sources and entry.is_file() and
            entry.resolve(strict=True) == entry,
            'staging source symlink/nonfile')
    data = entry.read_bytes()
    require(gitblob(data) == head_blob(identity),
            'uncommitted source bytes: ' + identity)
    return data


def audit_staged_graph(graph, state, root_lock, sdk, stage, scratch, r, env):
    expected = pinned(root_lock)
    local_id = local_sdk_identity(sdk)
    require(local_id not in expected, 'local SDK identity collision')
    seen, local_graph = {}, 0
    pending = list(graph['dependencies'])
    while pending:
        node = pending.pop()
        identity = node['identity']
        if identity == local_id:
            local_graph += 1
            require(node['name'] == 'Swift-MCP-SDK' and Path(node['url']).is_absolute() and
                    Path(node['url']).resolve(strict=True) == sdk, 'unexpected local SDK graph identity/name/path')
        else:
            value = (r.normalized(node['url']), node['version'])
            require(identity not in seen or seen[identity] == value, 'inconsistent graph remote identity')
            seen[identity] = value
        pending.extend(node['dependencies'])
    require(local_graph >= 1, 'missing local SDK graph node')
    require(set(seen) == set(expected), 'graph does not contain exact 27 remote pins')
    rows = state['object']['dependencies']
    remote, local = [], []
    for item in rows:
        ref = item['packageRef']
        if ref['kind'] == 'remoteSourceControl':
            remote.append(item)
        else:
            validate_local_workspace_entry(ref, sdk)
            local.append(item)
    require(len(local) == 1, 'not exactly one local SDK workspace entry')
    filtered = {**state, 'object': {**state['object'], 'dependencies': remote}}
    checkouts = r.workspace_checkouts(expected, filtered, scratch / 'checkouts')
    for identity, pin in expected.items():
        require(seen[identity] == (r.normalized(pin['location']), pin['state']['version']),
                'remote source/version mismatch: ' + identity)
        checkout = checkouts[identity]
        require(r.git(checkout, 'rev-parse', 'HEAD', env=env) == pin['state']['revision'],
                'wrong remote revision: ' + identity)
        require(not r.git(checkout, 'status', '--porcelain', '--untracked-files=all', env=env),
                'dirty remote checkout: ' + identity)
    return 'MATCH_LOCAL_SDK_AND_27_REMOTE_LOCKED_CHECKOUTS'


def validate_run007(summary, receipt, full_output):
    require((summary['status'], summary['sdk'], summary['tree'], summary['lock']) ==
            ('HOLD', OLD_HEAD, OLD_TREE, LOCK) and summary['prior_receipts_unchanged'] is True and
            summary['error'] == 'debug-full did not complete successfully', 'Run 007 summary mismatch')
    expected = {'preserve-source': 0, 'checkout': 0, 'graph-before': 0, 'debug-build': 0,
                'debug-mrtr': 0, 'debug-discovery': 0, 'debug-focus': 0, 'debug-full': 1}
    require(set(summary['stages']) == set(expected) and all(summary['stages'][k]['exit'] == v for k, v in expected.items()),
            'Run 007 stage inventory mismatch')
    require(summary['stages']['graph-before']['audit'] == 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS'
            and summary['stages']['debug-mrtr']['classification'] == 'NAMED_WITNESSES_MATCH_PENDING_REVIEW'
            and summary['stages']['debug-focus']['classification'] == 'NAMED_WITNESSES_MATCH_PENDING_REVIEW',
            'Run 007 positive gates missing')
    require(receipt['stage'] == 'debug-full' and receipt['exit'] == 1 and
            receipt['reason'] == 'completed' and receipt['cleanup'] == 'JOINED' and
            receipt['error_type'] is None and
            receipt['stdout_sha256'] == HISTORICAL['debug-full.stdout'] and
            receipt['stderr_sha256'] == HISTORICAL['debug-full.stderr'], 'Run 007 full receipt mismatch')
    require(receipt['command'] == ['swift', 'test', '--package-path', str(OLD_SDK), '--scratch-path',
            str(RUNS[3] / 'scratch'), '--cache-path', str(RUNS[3] / 'cache'), '--disable-automatic-resolution',
            '--jobs', '2', '-c', 'debug', '--no-parallel', '--skip-build'], 'Run 007 full command mismatch')
    pos = re.findall(r'^✔ Test run with (\d+) tests? in \d+ suites? passed after ', full_output, re.M)
    neg = re.findall(r'^✘ Test run with (\d+) tests? in \d+ suites? failed after ', full_output, re.M)
    require(len(pos) == 15 and len(neg) == 6 and sum(map(int, pos + neg)) == 853,
            'Run 007 target aggregate inventory mismatch')
    issues = re.findall(r'^✘ Test .* recorded an issue', full_output, re.M)
    failures = re.findall(r'^✘ Test (?!run with )(.+?) failed after ', full_output, re.M)
    require(len(issues) == 70 and len(failures) == 33, 'Run 007 failed function/issue inventory mismatch')



def validate_run007_link(p, snapshots, hashes, scratch, cache):
    """Run 007 refers to Runs 003-006; never substitute the Run 006 validator."""
    require((p['status'], p['sdk'], p['tree'], p['lock'],
             p['prior_sdk'], p['prior_tree'], p['prior_graph_audit']) ==
            ('READY_TO_ATTEMPT_NOT_QUALIFIED', OLD_HEAD, OLD_TREE, LOCK,
             PRIOR007_HEAD, PRIOR007_TREE, 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS') and
            p['historical_receipts_by_run'] == {str(n): snapshots[n] for n in (3, 4, 5, 6)} and
            p['historical_driver_sha256_by_run'] == {str(n): hashes[n] for n in (3, 4, 5, 6)} and
            p['scratch'] == str(scratch) and p['cache'] == str(cache) and
            p['cache_bytes_mutable'] is True, 'Run 007 historical evidence link mismatch')


def self_test():
    root = {'version': 3, 'originHash': 'a'*64, 'pins': []}
    for i in range(27):
        root['pins'].append({'identity': f'remote-{i}', 'kind': 'remoteSourceControl',
            'location': f'https://example.invalid/{i}', 'state': {'version': '1.0.0', 'revision': f'{i:040x}'}})
    require(compare_staged_lock(root, copy.deepcopy(root)) == 'IDENTICAL_27_REMOTE_PINS', 'positive pin identity')
    alternate = copy.deepcopy(root); alternate['originHash'] = 'b'*64
    require(compare_staged_lock(root, alternate) == 'IDENTICAL_27_REMOTE_PINS', 'origin hash change is expected')
    count = 2
    for modifier in ('missing', 'extra', 'version', 'revision', 'location', 'duplicate', 'origin', 'kind'):
        bad = copy.deepcopy(root)
        if modifier == 'missing': bad['pins'].pop()
        elif modifier == 'extra': bad['pins'].append({'identity': 'unplanned', 'kind': 'remoteSourceControl', 'location': 'x', 'state': {'version':'1','revision':'2'}})
        elif modifier == 'version': bad['pins'][0]['state']['version'] = '2.0.0'
        elif modifier == 'revision': bad['pins'][0]['state']['revision'] = 'unexpected'
        elif modifier == 'location': bad['pins'][0]['location'] = 'https://other.invalid'
        elif modifier == 'duplicate': bad['pins'][1]['identity'] = bad['pins'][0]['identity']
        elif modifier == 'origin': bad['originHash'] = 'invalid'
        elif modifier == 'kind': bad['pins'][1]['kind'] = 'fileSystem'
        try: compare_staged_lock(root, bad)
        except RuntimeError: count += 1
        else: raise RuntimeError('invalid lock accepted: ' + modifier)
    for package in PACKAGES.values():
        original = '.package(name: "Swift-MCP-SDK", path: "' + package['old_rel'] + '")'
        changed = staged_manifest(original, package['old_rel'], SDK)
        require(changed == '.package(name: "Swift-MCP-SDK", path: "' + str(SDK) + '")', 'wrong staged manifest')
        count += 1
        for bad in (original + original, original.replace('Swift-MCP-SDK', 'other'), original.replace(package['old_rel'], '/tmp/other')):
            try: staged_manifest(bad, package['old_rel'], SDK)
            except RuntimeError: count += 1
            else: raise RuntimeError('invalid manifest accepted')
    sample = {'a': 1}
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        p = Path(td)/'test.json'
        p.write_text('{"a":1,"a":2}')
        try: read_json(p)
        except RuntimeError: count += 1
        else: raise RuntimeError('duplicate JSON key accepted')
        p.write_text(json.dumps(sample))
        require(read_json(p) == sample, 'valid JSON rejected'); count += 1

    # Synthetic reproduction of the actual Run 002 SwiftPM 6.4.2 local
    # workspace entry, with each distinct identity/name/path invariant mutated.
    with tempfile.TemporaryDirectory() as td:
        local_sdk = Path(td) / 'rc1-p05-source-r6a-fixtures'
        local_sdk.mkdir()
        record = {'identity': local_sdk.name.lower(), 'kind': 'fileSystem',
                  'location': str(local_sdk), 'name': local_sdk.name}
        validate_local_workspace_entry(record, local_sdk)
        count += 1
        for key, value in (('identity', 'swift-mcp-sdk'),
                           ('name', 'Swift-MCP-SDK'),
                           ('kind', 'remoteSourceControl'),
                           ('location', str(local_sdk.parent)),
                           ('location', local_sdk.name)):
            bad = dict(record); bad[key] = value
            try:
                validate_local_workspace_entry(bad, local_sdk)
            except RuntimeError:
                count += 1
            else:
                raise RuntimeError('invalid local workspace ref accepted: ' + key)
        unexpected = dict(record, unadmitted='x')
        try:
            validate_local_workspace_entry(unexpected, local_sdk)
        except RuntimeError:
            count += 1
        else:
            raise RuntimeError('unknown local workspace field accepted')
        alias = Path(td) / 'alias'
        alias.symlink_to(local_sdk, target_is_directory=True)
        other = dict(record, location=str(alias))
        try:
            validate_local_workspace_entry(other, local_sdk)
        except RuntimeError:
            count += 1
        else:
            raise RuntimeError('alternate local SDK path accepted')

    # Only the exact source-owned ExampleSupport link is materializable.
    # All tests operate in temporary, unrelated paths, not the SDK checkout.
    def staged_link_probe(change='valid'):
        with tempfile.TemporaryDirectory() as td:
            sdk = Path(td) / 'sdk'
            link_rel = 'Examples/StdioServer/Sources/ExampleSupport/ExampleCatalog.swift'
            target_rel = 'Examples/Shared/ExampleCatalog.swift'
            entry, target = sdk / link_rel, sdk / target_rel
            entry.parent.mkdir(parents=True)
            target.parent.mkdir(parents=True)
            text = '../../../Shared/ExampleCatalog.swift'
            data = b'// test-owned example support\\n'
            target.write_bytes(data)
            entry.symlink_to(text)
            authority = {link_rel: {'link_text': text,
                                   'link_blob': gitblob(os.fsencode(text)),
                                   'target': target_rel, 'target_blob': gitblob(data)}}
            blob_map = {link_rel: authority[link_rel]['link_blob'],
                        target_rel: authority[link_rel]['target_blob']}
            if change == 'alter-link':
                entry.unlink(); entry.symlink_to('../../../Shared/other.swift')
            if change == 'missing-target': target.unlink()
            if change == 'alter-target': target.write_bytes(b'changed source')
            if change == 'wrong-link-commit': blob_map[link_rel] = 'f' * 40
            if change == 'wrong-target-commit': blob_map[target_rel] = 'f' * 40
            if change == 'target-symlink':
                target.unlink()
                source = sdk / 'external.swift'; source.write_bytes(data)
                target.symlink_to(source)
            if change == 'regular-replacement':
                entry.unlink(); entry.write_bytes(data)
            if change == 'unapproved-path': authority = {}
            def lookup(path): return blob_map.get(path, 'a' * 40)
            return source_staging_bytes(sdk, entry, lookup, authority)
    require(staged_link_probe() == b'// test-owned example support\\n',
            'valid source-owned symlink not materialized')
    count += 1
    for change in ('alter-link', 'missing-target', 'alter-target',
                   'wrong-link-commit', 'wrong-target-commit',
                   'target-symlink', 'regular-replacement', 'unapproved-path'):
        try:
            staged_link_probe(change)
        except (RuntimeError, OSError):
            count += 1
        else:
            raise RuntimeError('invalid linked source accepted: ' + change)
    # Ordinary committed Swift sources still require exact HEAD blob identity.
    with tempfile.TemporaryDirectory() as td:
        sdk = Path(td) / 'sdk'
        ordinary = sdk / 'Tools/StdioFixture/Sources/StdioFixture/main.swift'
        ordinary.parent.mkdir(parents=True)
        ordinary.write_bytes(b'// regular tracked Swift file')
        data = source_staging_bytes(
            sdk, ordinary, lambda _: gitblob(ordinary.read_bytes()))
        require(data == ordinary.read_bytes(), 'ordinary committed file changed')
        count += 1
        try:
            source_staging_bytes(sdk, ordinary, lambda _: 'f' * 40)
        except RuntimeError:
            count += 1
        else:
            raise RuntimeError('uncommitted ordinary source accepted')
    snapshots = {n: {'receipt': str(n)} for n in (3, 4, 5, 6, 7)}
    hashes = {n: f'{n:064x}' for n in snapshots}
    linked = {'status': 'READY_TO_ATTEMPT_NOT_QUALIFIED',
              'sdk': OLD_HEAD, 'tree': OLD_TREE, 'lock': LOCK,
              'prior_sdk': PRIOR007_HEAD, 'prior_tree': PRIOR007_TREE,
              'prior_graph_audit': 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS',
              'historical_receipts_by_run': {str(n): snapshots[n] for n in (3, 4, 5, 6)},
              'historical_driver_sha256_by_run': {str(n): hashes[n] for n in (3, 4, 5, 6)},
              'scratch': 'scratch', 'cache': 'cache', 'cache_bytes_mutable': True}
    validate_run007_link(linked, snapshots, hashes, 'scratch', 'cache'); count += 1
    for field in linked:
        bad = copy.deepcopy(linked)
        bad[field] = 'incorrect'
        try:
            validate_run007_link(bad, snapshots, hashes, 'scratch', 'cache')
        except RuntimeError:
            count += 1
        else:
            raise RuntimeError('Run 007 negative evidence link accepted: ' + field)
    print(f'P05_R6B_EVIDENCE_CONTROLS={count} PASS')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--host-window-confirmed', action='store_true')
    parser.add_argument('--staged-pin-reconciliation-confirmed', action='store_true')
    parser.add_argument('--run-dir', type=Path, default=ROOT / 'rc1-p05-fixture-r6b-001')
    parser.add_argument('--modes', choices=['debug', 'both'], default='debug')
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    require(not args.execute or (args.host_window_confirmed and args.staged_pin_reconciliation_confirmed
            and not args.self_test), 'execute requires explicit host window and staged pin reconciliation opt-in')
    if args.self_test:
        self_test()
        return 0
    for name, expected in HERE_HELPERS.items():
        require(gitblob((HERE/name).read_bytes()) == expected,
                'helper Git blob mismatch: ' + name)
    import rc1_diagnostic as r
    import run_integrated_checkpoint as c
    import run_integrated_checkpoint_warm_r5 as r5
    import p05_fixture_classifier as fixture_classifier
    from run_loopback_bearer_warm import inventory
    c.self_test()
    fixture_classifier.self_test()
    self_test()
    host = c.host_probe('x86_64')
    require(not host['reasons'], 'host/toolchain mismatch: ' + str(host['reasons']))
    require(platform.system() == 'Linux' and platform.machine() == 'x86_64', 'wrong native host')
    out = args.run_dir.absolute()
    require(out.parent == ROOT and out.name.startswith('rc1-p05-fixture-r6b-') and
            not out.exists() and not out.is_symlink(), 'run-dir must be new under /workspaces')
    require(SDK.is_dir() and OLD_SDK.is_dir(), 'missing SDK worktree')
    require((RUNS[3]/'scratch').is_dir() and (RUNS[3]/'cache').is_dir(), 'missing warm root build paths')
    require(min(r.free(ROOT), r.free(Path('/')), r.free(SDK)) >= ENTRY, 'initial 16 GiB guard')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8', 'LC_ALL':'C.UTF-8',
           'GIT_TERMINAL_PROMPT':'0', 'GIT_OPTIONAL_LOCKS':'0', 'GIT_CONFIG_GLOBAL':'/dev/null',
           'GIT_CONFIG_NOSYSTEM':'1'}
    r.SDK, r.TREE, r.LOCK = SDK_HEAD, SDK_TREE, LOCK
    r.exact_source(SDK, env)
    require(r.git(OLD_SDK, 'rev-parse', 'HEAD', env=env) == OLD_HEAD and
            r.git(OLD_SDK, 'rev-parse', 'HEAD^{tree}', env=env) == OLD_TREE and
            not r.git(OLD_SDK, 'status', '--porcelain', '--untracked-files=all', env=env),
            'original Run007 source not exactly preserved')
    for p in (SDK, OLD_SDK):
        detached = subprocess.run(['git', '-C', str(p), 'symbolic-ref', '-q', 'HEAD'], env=env, capture_output=True, timeout=30)
        require(detached.returncode == 1, 'source worktree must be detached: ' + str(p))
    root_bytes = (SDK/'Package.resolved').read_bytes()
    require(sha256(SDK/'Package.resolved') == LOCK, 'root lock bytes differ')
    root_lock = read_json(SDK/'Package.resolved')
    require(len(pinned(root_lock)) == 27, 'unexpected root pin count')
    for spec in PACKAGES.values():
        package = SDK/spec['path']
        for name, blob in (('Package.swift', spec['manifest_blob']), ('Package.resolved', spec['lock_blob'])):
            file = package/name
            require(file.is_file() and not file.is_symlink() and gitblob(file.read_bytes()) == blob,
                    'original fixture manifest/lock blob mismatch: ' + str(file))
    for file, expected in HISTORICAL.items():
        require(sha256(RUNS[7]/file) == expected, 'Run007 terminal hash mismatch: ' + file)
    require(sha256(DRIVERS[7]) == DRIVER007, 'Run007 driver SHA mismatch')
    validate_run007(read_json(RUNS[7]/'summary.json'), read_json(RUNS[7]/'debug-full.json'),
                    (RUNS[7]/'debug-full.stdout').read_text(errors='replace'))
    def snapshot():
        return ({n: inventory(r, path) for n, path in RUNS.items()},
                {n: sha256(path) for n, path in DRIVERS.items()})
    old_snapshots, old_drivers = snapshot()
    # Each historical preflight is validated against its own source transition.
    # Run 006 = R3 -> R4; Run 007 = R4 -> R5. The latter must not be
    # passed to the Run 006 validator (the former caused the first R6-B HOLD).
    r5.validate_run006_link(read_json(RUNS[6]/'preflight.json'), old_snapshots, old_drivers,
                            RUNS[3]/'scratch', RUNS[3]/'cache')
    validate_run007_link(read_json(RUNS[7]/'preflight.json'), old_snapshots, old_drivers,
                         RUNS[3]/'scratch', RUNS[3]/'cache')
    preflight = {'status':'READY_TO_ATTEMPT_NOT_QUALIFIED','sdk':SDK_HEAD,'tree':SDK_TREE,'root_lock_sha256':LOCK,
                 'historical_terminal':HISTORICAL,'historical_driver_sha256':DRIVER007,
                 'run007_previous_receipts_by_run':old_snapshots, 'run007_previous_drivers_by_run':old_drivers,
                 'fixture_sources':{k:spec['path'] for k,spec in PACKAGES.items()},
                 'staging_lock':'root 27 pins, explicit staged-only --force-resolved-versions resolve',
                 'modes': ['debug', 'release'] if args.modes == 'both' else ['debug'],
                 'fixture_test_functions':len(fixture_classifier.EXPECTED),
                 'fixture_minimum_cases':sum(fixture_classifier.EXPECTED.values()),
                 'build_free_bytes':r.free(ROOT), 'network_isolated':False}
    print(json.dumps(preflight, indent=2))
    if not args.execute:
        return 0
    r.enable_subreaper()
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for sub in ('home', 'tmp', 'cache', 'packages', 'scratch'):
        (out/sub).mkdir()
    env.update(HOME=str(out/'home'), TMPDIR=str(out/'tmp'), XDG_CACHE_HOME=str(out/'cache'))
    (out/'preflight.json').write_text(json.dumps(preflight, indent=2)+'\n')
    result = {'status':'HOLD','sdk':SDK_HEAD,'tree':SDK_TREE,'root_lock_sha256':LOCK,
              'scope':'R6-B native fixture qualification only; R6-A/C/D, full root and release admission remain independent',
              'stages':{},'binaries':{},'gate':{},'staging_lock':'NOT_RUN'}
    modes = ['debug','release'] if args.modes == 'both' else ['debug']
    binaries = {}
    def unchanged():
        r.exact_source(SDK, env)
        require(sha256(SDK/'Package.resolved') == LOCK, 'root lock mutation')
        require(r.git(OLD_SDK, 'rev-parse', 'HEAD', env=env) == OLD_HEAD and
                not r.git(OLD_SDK, 'status', '--porcelain', '--untracked-files=all', env=env),
                'old R5 source mutation')
        require(snapshot() == (old_snapshots, old_drivers), 'historical receipt/driver mutation')
    def stage(command, name, timeout):
        unchanged()
        rc = r.run_owned(command, name, timeout, SDK, out, env)
        receipt = read_json(out/(name+'.json'))
        result['stages'][name] = {'exit':rc,'reason':receipt['reason'],'cleanup':receipt['cleanup']}
        unchanged()
        require(rc == 0 and receipt['reason'] == 'completed' and receipt['cleanup'] == 'JOINED',
                name + ' did not complete successfully')
    def stage_source(key, spec):
        src = SDK/spec['path']
        dst = out/'packages'/key
        dst.mkdir()
        files = [src/'Package.swift'] + sorted((src/'Sources').rglob('*.swift'))
        require(files and len(files) > 1, 'missing staged source files')
        def head_blob(path):
            return r.git(SDK, 'rev-parse', 'HEAD:' + path, env=env)
        for entry in files:
            rel = entry.relative_to(src)
            target = dst/rel
            target.parent.mkdir(parents=True, exist_ok=True)
            data = source_staging_bytes(SDK, entry, head_blob)
            if rel == Path('Package.swift'):
                data = staged_manifest(data.decode('utf-8'), spec['old_rel'], SDK).encode('utf-8')
            target.write_bytes(data)
        (dst/'Package.resolved').write_bytes(root_bytes)
        require(sha256(dst/'Package.resolved') == LOCK, 'staged lock copy differs')
        return dst
    try:
        for key, spec in PACKAGES.items():
            package = stage_source(key, spec)
            scratch = out/'scratch'/key
            scratch.mkdir()
            common = ['--package-path', str(package), '--scratch-path', str(scratch), '--cache-path', str(out/'cache')]
            # This deliberate resolution is restricted to *staged* package copies.
            # Root and original fixture locks remain immutable, and any pin change stops the run.
            stage(['swift','package',*common,'--force-resolved-versions','resolve'],key+'-staged-resolve',1800)
            staged = read_json(package/'Package.resolved')
            result['staging_lock'] = compare_staged_lock(root_lock, staged)
            original_lock_after = sha256(package/'Package.resolved')
            stage(['swift','package',*common,'--disable-automatic-resolution','show-dependencies',
                   '--format','json'], key+'-graph',600)
            require(sha256(package/'Package.resolved') == original_lock_after, 'graph changed staged lock')
            audit = audit_staged_graph(read_json(out/(key+'-graph.stdout')), read_json(scratch/'workspace-state.json'),
                                       root_lock, SDK, package, scratch, r, env)
            result['stages'][key+'-graph']['audit'] = audit
            result['binaries'][key] = {'staged_package':str(package),'staged_lock_sha256':original_lock_after,
                'root_pins':'IDENTICAL_27_REMOTE_PINS','source_sha256':{str(p.relative_to(package)):sha256(p)
                       for p in package.rglob('*.swift') if p.is_file()}}
            # Each package receives separate caches and checkout evidence; no root scratch cross-contamination.
            for mode in modes:
                stage(['swift','build',*common,'--disable-automatic-resolution','--jobs','2','-c',mode],
                      key+'-'+mode+'-build',5400)
                require(sha256(package/'Package.resolved') == original_lock_after, 'build changed staged lock')
                stage(['swift','build',*common,'--disable-automatic-resolution','-c',mode,'--show-bin-path'],
                      key+'-'+mode+'-bin-path',120)
                outpath = (out/(key+'-'+mode+'-bin-path.stdout')).read_text().strip()
                require(len(outpath.splitlines()) == 1 and Path(outpath).is_absolute(), 'invalid bin-path response')
                binary = Path(outpath)/spec['executable']
                require(binary.is_file() and not binary.is_symlink() and os.access(binary,os.X_OK)
                        and binary.resolve(strict=True) == binary and binary.is_relative_to(scratch),
                        'binary outside admitted scratch path')
                binaries[(key,mode)] = (binary,sha256(binary))
                result['binaries'][key][mode] = {'path':str(binary),'sha256':binaries[(key,mode)][1],
                    'bytes':binary.stat().st_size}
        for mode in modes:
            stage_env = dict(env)
            for key, spec in PACKAGES.items():
                binary, digest = binaries[(key,mode)]
                require(sha256(binary) == digest, 'fixture binary drift before native test')
                stage_env[spec['env']] = str(binary)
            old_env = env
            env = stage_env
            # The root test stage is separately targeted: no failures are skipped or ignored.
            args_test = ['swift','test','--package-path',str(SDK), '--scratch-path',
                         str(RUNS[3]/'scratch'), '--cache-path',str(RUNS[3]/'cache'),
                         '--disable-automatic-resolution','--jobs','2','-c',mode,'--no-parallel',
                         '--filter','|'.join(fixture_classifier.EXPECTED)]
            try:
                # Record real nonzero exits, always classify available stdout.
                try:
                    stage(args_test, mode+'-fixture-gate',5400)
                finally:
                    log = out/(mode+'-fixture-gate.stdout')
                    err = out/(mode+'-fixture-gate.stderr')
                    if log.is_file() and err.is_file():
                        classification = fixture_classifier.classify(log.read_text(errors='replace')+'\n'+
                                    err.read_text(errors='replace'))
                        (out/(mode+'-fixture-gate.classification.json')).write_text(json.dumps(classification,indent=2)+'\n')
                        result['gate'][mode] = {'clean':classification['clean'],'total_functions':classification['total_functions'],
                                               'minimum_cases':classification['minimum_cases']}
                require(result['gate'][mode]['clean'], mode+' fixture gate classification HOLD')
            finally:
                env = old_env
            for key, spec in PACKAGES.items():
                binary,digest = binaries[(key,mode)]
                require(sha256(binary) == digest, 'fixture binary changed during native test')
        unchanged()
        result['status'] = 'R6B_NATIVE_FIXTURE_GATES_PENDING_INDEPENDENT_REVIEW'
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        result['error'] = str(error)
    finally:
        try: result['historical_receipts_unchanged'] = snapshot() == (old_snapshots,old_drivers)
        except Exception as error:
            result['historical_receipts_unchanged'] = False
            result['integrity_error'] = str(error)
        if not result['historical_receipts_unchanged']:
            result['status'] = 'INTEGRITY_FAIL'
        (out/'summary.json').write_text(json.dumps(result,indent=2)+'\n')
        print(json.dumps(result,indent=2))
    return 0 if result['status'] == 'R6B_NATIVE_FIXTURE_GATES_PENDING_INDEPENDENT_REVIEW' else 1


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        print('HOLD:',type(error).__name__,str(error),file=sys.stderr)
        sys.exit(1)
