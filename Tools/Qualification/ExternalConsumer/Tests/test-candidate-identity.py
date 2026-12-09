#!/usr/bin/env python3
"""Exercise actual preparation/audit CLIs in disposable local Git fixtures.

No network, SwiftPM resolution, SDK compilation or native admission is claimed.
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPTS = HERE.parent if (HERE.parent / 'candidate_identity.py').is_file() else HERE
PREFIX = Path('Tools/Qualification/ExternalConsumer')
checks = 0


def run(*args, cwd=None):
    return subprocess.run(args, cwd=cwd, capture_output=True, text=True)


def ok(condition, label):
    global checks
    checks += 1
    if not condition:
        raise AssertionError(label)


def git(root, *args):
    p = run('git', '-C', str(root), *args)
    if p.returncode:
        raise RuntimeError(p.stderr)
    return p.stdout.strip()


def init(root):
    root.mkdir()
    git(root, 'init', '-q')
    git(root, 'config', 'user.name', 'Synthetic consumer witness')
    git(root, 'config', 'user.email', 'synthetic@example.invalid')


def commit(root, message):
    git(root, 'add', '.')
    git(root, 'commit', '-qm', message)
    return git(root, 'rev-parse', 'HEAD')


def expect_failure(process, reason):
    ok(process.returncode != 0 and reason in process.stderr, reason + '\n' + process.stderr)


def mutate(path, data, operation, reason):
    previous = path.read_bytes() if path.exists() else None
    try:
        path.write_bytes(data)
        expect_failure(operation(), reason)
    finally:
        if previous is None:
            path.unlink()
        else:
            path.write_bytes(previous)


with tempfile.TemporaryDirectory(prefix='p04-identity-') as tmp:
    root = Path(tmp).resolve()
    sdk = root / 'sdk'
    init(sdk)
    template = sdk / PREFIX
    (template / 'Sources/Fixture').mkdir(parents=True)
    for name in ('candidate_identity.py', 'prepare.py', 'audit-resolution.py'):
        shutil.copyfile(SCRIPTS / name, template / name)
    for name in ('verify-raw-stdio.py', 'verify-https-oauth.py'):
        (template / name).write_text('# synthetic fixture only\n')
    (template / 'Sources/Fixture/main.swift').write_text('print("fixture")\n')
    (template / 'Package.swift').write_text('''// swift-tools-version: 6.4
.package(url: "https://github.com/ThorFuchs/Swift-MCP-SDK.git", revision: "0000000000000000000000000000000000000000"),
.package(url: "https://github.com/ThorFuchs/Swift-JSON.git", exact: "1.9.0"),
.package(url: "https://github.com/swift-server/async-http-client.git", exact: "1.35.0"),
''')
    dependencies = {}
    pins = []
    for identity, version, url in [('swift-json', '1.9.0', 'https://github.com/ThorFuchs/Swift-JSON.git'),
                                    ('async-http-client', '1.35.0', 'https://github.com/swift-server/async-http-client.git')]:
        dep = root / identity
        init(dep)
        (dep / 'witness').write_text(identity)
        sha = commit(dep, 'synthetic dependency')
        dependencies[identity] = dep
        pins.append({'identity': identity, 'kind': 'remoteSourceControl', 'location': url,
                     'state': {'revision': sha, 'version': version}})
    lock = sdk / 'Package.resolved'
    lock.write_text(json.dumps({'version': 3, 'pins': pins}) + '\n')
    selected = commit(sdk, 'selected synthetic SDK')
    output = root / 'output'
    output.mkdir()
    def prepare(rev=selected, parent=output, lock_path=lock):
        return run(sys.executable, '-B', str(template / 'prepare.py'), '--sdk-revision', rev,
                   '--root-lock', str(lock_path), '--parent', str(parent))
    expect_failure(prepare('main'), 'exact nonzero lowercase commit SHA')
    expect_failure(prepare('1' * 40), 'Checkout revision mismatch')
    expect_failure(prepare(parent=sdk), 'Consumer must be outside SDK checkout')
    other_lock = root / 'other-lock'
    other_lock.write_bytes(lock.read_bytes())
    expect_failure(prepare(lock_path=other_lock), 'Select the SDK checkout root lock')
    mutate(template / 'Sources/Fixture/main.swift', b'// changed\n', prepare, 'Dirty SDK checkout')
    p = prepare()
    ok(p.returncode == 0, 'prepare success: ' + p.stderr)
    prepared = json.loads(p.stdout)
    dest = Path(prepared['consumer_directory'])
    ok(prepared['status'] == 'SEEDED_NOT_RESOLVED' and prepared['sdk_revision'] == selected, 'seed identity')
    ok(prepared['sdk_tree'] == git(sdk, 'rev-parse', 'HEAD^{tree}'), 'seed tree')
    ok(('revision: "' + selected + '"').encode() in (dest / 'Package.swift').read_bytes(), 'manifest replacement')
    def audit():
        return run(sys.executable, '-B', str(dest / 'audit-resolution.py'))
    expect_failure(audit(), 'a seeded lock is not resolution evidence')
    checkouts = dest / '.build/checkouts'
    checkouts.mkdir(parents=True)
    for identity, origin in {'swift-mcp-sdk': sdk, **dependencies}.items():
        git(checkouts, 'clone', '-q', '--no-hardlinks', str(origin), identity)
    p = audit()
    ok(p.returncode == 0, 'synthetic checkout audit: ' + p.stderr)
    result = json.loads(p.stdout)
    ok(result['sdk_revision'] == selected and result['resolved_root_dependencies'] == 2, 'synthetic audit identity')
    source = dest / 'Sources/Fixture/main.swift'
    mutate(source, b'// changed\n', audit, 'Prepared fixture differs')
    mutate(dest / 'Sources/extra.swift', b'// extra\n', audit, 'Unexpected or missing prepared source')
    mutate(dest / 'Package.swift', b'// changed\n', audit, 'Prepared fixture differs')
    mutate(dest / 'ExpectedRootPins.json', b'{}', audit, 'Root lock identity mismatch')
    altered = json.loads((dest / 'ExpectedCandidate.json').read_text())
    altered['sdk_tree'] = 'f' * 40
    mutate(dest / 'ExpectedCandidate.json', json.dumps(altered).encode(), audit, 'Candidate receipt differs')
    altered = json.loads((dest / 'Package.resolved').read_text())
    next(p for p in altered['pins'] if p['identity'] == 'swift-json')['state']['version'] = '9.9.9'
    mutate(dest / 'Package.resolved', json.dumps(altered).encode(), audit, 'Unexpected or changed dependencies')
    mutate(checkouts / 'swift-json/witness', b'changed', audit, 'Checkout mismatch or dirty')
    ok(audit().returncode == 0, 'restored synthetic audit')
    # A clean candidate with a new lock but an unchanged fixture direct version
    # must not silently change its SwiftPM manifest.
    pins[0]['state']['version'] = '1.11.0'
    lock.write_text(json.dumps({'version': 3, 'pins': pins}) + '\n')
    successor = commit(sdk, 'synthetic graph change')
    expect_failure(prepare(successor), 'Review fixture direct dependency version: swift-json')
print(f'P04_SYNTHETIC_GIT_IDENTITY_CHECKS={checks} PASS')
