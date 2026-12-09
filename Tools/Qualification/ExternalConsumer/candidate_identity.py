#!/usr/bin/env python3
"""Source-bound external consumer preparation and audit helpers (not a resolver)."""
import hashlib
import json
import re
import subprocess
from pathlib import Path

SDK_URL = 'https://github.com/ThorFuchs/Swift-MCP-SDK.git'
TEMPLATE_PATH = 'Tools/Qualification/ExternalConsumer'
PLACEHOLDER = '0' * 40
FILES = ('Package.swift', 'Sources', 'candidate_identity.py', 'audit-resolution.py',
         'verify-raw-stdio.py', 'verify-https-oauth.py')


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args])


def revision(value):
    require(isinstance(value, str) and re.fullmatch('[0-9a-f]{40}', value) is not None
            and value != PLACEHOLDER, 'An exact nonzero lowercase commit SHA is required')
    return value


def pins(data):
    document = json.loads(data)
    require(document['version'] == 3, 'Unexpected lock version')
    result = {p['identity']: p for p in document['pins']}
    require(len(result) == len(document['pins']), 'Duplicate pin identity')
    return result


def prepared_manifest(template, selected, root_pins):
    selected = revision(selected)
    require(template.count(PLACEHOLDER.encode()) == 1, 'Expected exactly one revision placeholder')
    require(b'revision: "' + PLACEHOLDER.encode() + b'"' in template, 'Invalid template pin')
    # These direct versions are intentional fixture constraints. Do not silently
    # change the fixture when the shipping graph changes; review its manifest.
    for name in ('swift-json', 'async-http-client'):
        pin = root_pins.get(name)
        require(pin is not None, 'Missing fixture dependency: ' + name)
        version = pin['state'].get('version')
        require(isinstance(version, str) and version, 'Fixture requires a versioned dependency: ' + name)
        suffix = ('.git", exact: "' + version + '")').encode()
        matches = [line for line in template.splitlines()
                   if b'.package(url:' in line and (('/' + ('Swift-JSON' if name == 'swift-json' else name) + '.git"').encode() in line)]
        require(len(matches) == 1 and suffix in matches[0], 'Review fixture direct dependency version: ' + name)
    return template.replace(PLACEHOLDER.encode(), selected.encode())


def tracked_fixture(root, selected):
    prefix = TEMPLATE_PATH + '/'
    rows = git(root, 'ls-tree', '-r', '-z', selected, '--', TEMPLATE_PATH).split(b'\0')
    files = {}
    for row in rows:
        if not row:
            continue
        header, raw_path = row.split(b'\t', 1)
        mode, kind, oid = header.decode().split()
        path = raw_path.decode()
        require(path.startswith(prefix), 'Unexpected fixture path')
        relative = path[len(prefix):]
        if relative not in FILES and not relative.startswith('Sources/'):
            continue
        require(mode in ('100644', '100755') and kind == 'blob', 'Nonregular fixture input: ' + relative)
        files[relative] = git(root, 'cat-file', 'blob', oid)
    require(all(name in files for name in FILES if name != 'Sources')
            and any(name.startswith('Sources/') for name in files), 'Incomplete tracked fixture')
    return files


def candidate_files(root, selected, root_lock):
    selected = revision(selected)
    require(git(root, 'rev-parse', 'HEAD').decode().strip() == selected, 'Checkout revision mismatch')
    require(not git(root, 'status', '--porcelain', '--untracked-files=all'), 'Dirty SDK checkout')
    exact_lock = git(root, 'show', selected + ':Package.resolved')
    require(root_lock == exact_lock, 'Root lock does not match selected commit')
    expected = pins(root_lock)
    require('swift-mcp-sdk' not in expected, 'Unexpected SDK self-pin')
    files = tracked_fixture(root, selected)
    files['Package.swift'] = prepared_manifest(files['Package.swift'], selected, expected)
    tree = git(root, 'rev-parse', selected + '^{tree}').decode().strip()
    return files, {'schema': 1, 'sdk_revision': selected, 'sdk_tree': tree,
                   'root_lock_sha256': digest(root_lock),
                   'root_pin_count': len(expected),
                   'fixture_files': {name: digest(data) for name, data in sorted(files.items())}}


def check_copy(root, files, receipt):
    for name, data in files.items():
        path = root / name
        require(path.is_file() and not path.is_symlink() and path.read_bytes() == data,
                'Prepared fixture differs: ' + name)
    actual_sources = {p.relative_to(root).as_posix() for p in (root / 'Sources').rglob('*') if p.is_file() or p.is_symlink()}
    require(actual_sources == {name for name in files if name.startswith('Sources/')},
            'Unexpected or missing prepared source')
    require(receipt['fixture_files'] == {name: digest(data) for name, data in sorted(files.items())},
            'Fixture manifest mismatch')
