#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Prepare/audit an actual standalone two-product SDK consumer; never resolve."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
HELPER = HERE if (HERE / 'candidate_identity.py').is_file() else HERE.parent / 'ExternalConsumer'
sys.path.insert(0, str(HELPER))
from candidate_identity import SDK_URL, digest, git, pins, require, revision

PREFIX = 'Tools/Qualification/MinimalHTTPConsumer/'
FILES = ('Package.swift', 'Sources/MinimalRemoteClient/RemoteClient.swift',
         'Sources/MinimalHTTPProbe/Probe.swift', 'prepare.py')
HELPER_PATH = 'Tools/Qualification/ExternalConsumer/candidate_identity.py'
MARKER = 'revision: "' + '0' * 40 + '"'


def check_version(version):
    if version is not None:
        require(re.fullmatch(r'(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?',
                             version) is not None, 'expected explicit semantic version')
    return version


def manifest(template, selected, version):
    selected, version = revision(selected), check_version(version)
    require(template.count(MARKER.encode()) == 1, 'manifest placeholder mismatch')
    binding = ('exact: "' + version + '"' if version is not None else
               'revision: "' + selected + '"').encode()
    return template.replace(MARKER.encode(), binding)


def tracked(root, selected, path):
    raw = git(root, 'ls-tree', '-z', selected, '--', path).split(b'\0')
    require(len(raw) == 2 and raw[-1] == b'', 'wrong tracked file inventory: '+path)
    header, observed = raw[0].split(b'\t', 1)
    mode, kind, oid = header.decode().split()
    require(observed.decode() == path and mode in ('100644','100755') and kind == 'blob',
            'unreviewed fixture input: '+path)
    return git(root, 'cat-file', 'blob', oid)


def candidate(root, selected, version):
    selected, version = revision(selected), check_version(version)
    require(git(root, 'rev-parse', 'HEAD').decode().strip() == selected and
            not git(root, 'status', '--porcelain', '--untracked-files=all'), 'SDK checkout mismatch or dirty')
    lock = tracked(root, selected, 'Package.resolved')
    require((root/'Package.resolved').read_bytes() == lock, 'root lock differs')
    baseline = pins(lock)
    require('swift-mcp-sdk' not in baseline, 'SDK self pin')
    files = {name: tracked(root, selected, PREFIX+name) for name in FILES}
    files['candidate_identity.py'] = tracked(root, selected, HELPER_PATH)
    files['Package.swift'] = manifest(files['Package.swift'], selected, version)
    record = {'schema':1, 'sdk_revision':selected,
              'sdk_tree':git(root, 'rev-parse', selected+'^{tree}').decode().strip(),
              'sdk_version':version, 'root_lock_sha256':digest(lock),
              'fixture_files':{name:digest(data) for name,data in sorted(files.items())}}
    return files, lock, record


def regular(path):
    require(path.is_file() and not path.is_symlink() and path.resolve(strict=True) == path,
            'noncanonical fixture file: '+str(path))
    return path.read_bytes()


def verify_version_tag(root, selected, version):
    if version is None:
        return
    matches = []
    for tag in (version, 'v'+version):
        command = ['git','-C',str(root),'rev-parse','--verify','refs/tags/'+tag+'^{commit}']
        p = subprocess.run(command, capture_output=True, text=True, timeout=30)
        if p.returncode == 0:
            matches.append(p.stdout.strip())
    require(matches and set(matches) == {selected}, 'version tag not bound to selected commit')


def prepare(root, selected, version, parent):
    root, parent = root.resolve(strict=True), parent.resolve(strict=True)
    require(parent.is_dir() and not parent.is_relative_to(root), 'consumer must be outside SDK')
    files, lock, record = candidate(root, selected, version)
    verify_version_tag(root, selected, version)
    dest = Path(tempfile.mkdtemp(prefix='swift-mcp-minimal-http-', dir=parent))
    for name,data in files.items():
        p = dest/name; p.parent.mkdir(parents=True, exist_ok=True); p.write_bytes(data)
    (dest/'ExpectedRootPins.json').write_bytes(lock)
    (dest/'ExpectedCandidate.json').write_text(json.dumps(record, sort_keys=True, indent=2)+'\n')
    seed = json.loads(lock)
    state = {'revision': selected}
    if version is not None: state['version'] = version
    seed['pins'].append({'identity':'swift-mcp-sdk', 'kind':'remoteSourceControl',
                         'location':SDK_URL, 'state':state})
    seed['pins'].sort(key=lambda row: row['identity'])
    (dest/'Package.resolved').write_text(json.dumps(seed, sort_keys=True, indent=2)+'\n')
    print(json.dumps({'status':'MINIMAL_CONSUMER_SEEDED_NOT_RESOLVED',
                      'directory':str(dest), **record}, indent=2))


def audit(root, scratch):
    root, scratch = root.resolve(strict=True), scratch.resolve(strict=True)
    record = json.loads(regular(root/'ExpectedCandidate.json'))
    selected = revision(record['sdk_revision'])
    version = check_version(record['sdk_version'])
    expected_bytes = regular(root/'ExpectedRootPins.json')
    require(record['schema'] == 1 and record['root_lock_sha256'] == digest(expected_bytes),
            'expected root lock mismatch')
    expected, actual = pins(expected_bytes), pins(regular(root/'Package.resolved'))
    require('swift-mcp-sdk' not in expected, 'SDK self pin')
    sdk_state = {'revision': selected}
    if version is not None: sdk_state['version'] = version
    require(actual.get('swift-mcp-sdk') == {'identity':'swift-mcp-sdk',
            'kind':'remoteSourceControl', 'location':SDK_URL, 'state':sdk_state}, 'wrong consumer SDK pin')
    require(set(actual) <= set(expected)|{'swift-mcp-sdk'} and all(
            actual[n] == expected[n] for n in actual if n != 'swift-mcp-sdk'), 'consumer pin drift')
    # A seeded Package.resolved alone cannot pass.
    state = json.loads(regular(scratch/'workspace-state.json'))
    rows = state['object']['dependencies']
    by_id = {row['packageRef']['identity']:row for row in rows}
    require(len(rows) == len(by_id) == len(actual) and set(by_id) == set(actual),
            'workspace pin inventory mismatch')
    checkout_root = scratch/'checkouts'
    require(checkout_root.is_dir() and checkout_root.resolve(strict=True) == checkout_root,
            'checkout directory not canonical')
    checkouts = {}
    for name,pin in actual.items():
        row, ref = by_id[name], by_id[name]['packageRef']
        checkout_state = row['state']['checkoutState']
        require(ref['kind'] == pin['kind'] == 'remoteSourceControl' and
                ref['location'] == pin['location'] and
                checkout_state['revision'] == pin['state']['revision'] and
                checkout_state.get('version') == pin['state'].get('version'),
                'workspace pin mismatch: '+name)
        sub = Path(row['subpath'])
        require(not sub.is_absolute() and len(sub.parts) == 1 and sub.name not in ('','.','..'),
                'invalid checkout path')
        p = checkout_root/sub
        require(p.is_dir() and p.resolve(strict=True) == p and not p.is_symlink(),
                'checkout is not canonical')
        require(git(p,'rev-parse','HEAD').decode().strip() == pin['state']['revision'] and
                not git(p,'status','--porcelain','--untracked-files=all'), 'checkout identity/cleanliness mismatch: '+name)
        checkouts[name] = p
    require(len(set(checkouts.values())) == len(actual) and
            {p for p in checkout_root.iterdir() if p.is_dir()} == set(checkouts.values()),
            'checkout inventory differs')
    files, lock, rebuilt = candidate(checkouts['swift-mcp-sdk'], selected, version)
    require(lock == expected_bytes and record == rebuilt, 'candidate reconstruction mismatch')
    for name,data in files.items():
        require(regular(root/name) == data, 'prepared file differs: '+name)
    require({p.relative_to(root).as_posix() for p in (root/'Sources').rglob('*')
             if p.is_file() or p.is_symlink()} == {name for name in files if name.startswith('Sources/')},
            'prepared source inventory differs')
    print(json.dumps({'status':'MINIMAL_CONSUMER_GRAPH_MATCH_PENDING_BUILD_AND_RUNTIME',
                      'sdk_revision':selected,'sdk_version':version,
                      'resolved_root_dependencies':len(set(actual)&set(expected)),
                      'root_pins_absent_from_consumer_lock':sorted(set(expected)-set(actual)),
                      'consumer_lock_sha256':digest(regular(root/'Package.resolved')),
                      'compiled_target_closure':'NOT_EXTRACTED',
                      'mobile_device_runtime':'NOT_RUN'}, indent=2))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='operation', required=True)
    p = sub.add_parser('prepare')
    p.add_argument('--sdk', required=True, type=Path)
    p.add_argument('--sdk-revision', required=True)
    p.add_argument('--sdk-version')
    p.add_argument('--parent', type=Path, default=Path(tempfile.gettempdir()))
    a = sub.add_parser('audit')
    a.add_argument('--scratch', type=Path, default=HERE/'.build')
    args = parser.parse_args()
    if args.operation == 'prepare':
        prepare(args.sdk, args.sdk_revision, args.sdk_version, args.parent)
    else:
        audit(HERE, args.scratch)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as error:
        print('HOLD:', type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
