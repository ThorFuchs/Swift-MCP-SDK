#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only recovery of two completed SEC04-A resolutions. No resume or admission."""
import argparse
import os
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
import resolve_sec04 as a

SDK = '397e842f5bbce0c9a9ff2b00f974c900121032eb'
TREE = '0fe4b13d072e0834db3f62d089a56dd29630a716'
AUDITOR = '961ec6acdec3e218089122bb199e837d27ca96e9'
LOCKS = [
    ('Package.resolved', '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16',
     '18342141b520f7cac05d324a958ceafe058eb5fc5de2c14a276e6a007aa9a7c6'),
    ('Tools/Conformance/SwiftFixture/Package.resolved', 'd6e147e44e768e23e2e233ee1dcd3516007b2404b3c6b7d229c29d2f03b773ad',
     '33f79562471d87c3f974ff4f960109162cfbde46969fa076f4c9ee6669cd31eb'),
]
require = a.require


def canonical(path):
    resolved = path.resolve(strict=True)
    require(path == resolved and path.is_dir(), 'expected canonical directory: ' + str(path))
    return resolved


def verify_receipt(stage, name, command, r):
    receipt = a.read_json(stage / (name + '.json'))
    require(receipt['stage'] == name and receipt['command'] == command,
            'stage command mismatch: ' + name)
    require(receipt['exit'] == 0 and receipt['reason'] == 'completed' and receipt['cleanup'] == 'JOINED',
            'stage was not completed and joined: ' + name)
    for suffix in ('stdout', 'stderr'):
        log = stage / (name + '.' + suffix)
        require(log.is_file() and not log.is_symlink() and r.digest(log) == receipt[suffix + '_sha256'],
                'log digest mismatch: ' + str(log))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk', required=True, type=Path)
    parser.add_argument('--run-dir', required=True, type=Path)
    parser.add_argument('--helpers', required=True, type=Path)
    args = parser.parse_args()
    sdk, out, helpers = map(canonical, (args.sdk, args.run_dir, args.helpers))
    require(a.blob(Path(a.__file__)) == AUDITOR, 'corrected auditor blob mismatch')
    for name, sha in a.HELPERS.items():
        require(a.blob(helpers / name) == sha, 'helper blob mismatch: ' + name)
    sys.path.insert(0, str(helpers))
    import rc1_diagnostic as r
    require(Path(r.__file__) == helpers / 'rc1_diagnostic.py', 'unexpected helper import')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8',
           'GIT_TERMINAL_PROMPT': '0', 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1',
           'GIT_OPTIONAL_LOCKS': '0'}
    paths = [row[0] for row in LOCKS]
    def source_check():
        require(r.git(sdk, 'rev-parse', 'HEAD', env=env) == SDK and
                r.git(sdk, 'rev-parse', 'HEAD^{tree}', env=env) == TREE, 'source identity mismatch')
        require(set(r.git(sdk, 'diff', '--name-only', 'HEAD', env=env).splitlines()) == set(paths) and
                not r.git(sdk, 'ls-files', '--others', '--exclude-standard', env=env), 'unexpected source delta')
        require(a.blob(sdk / a.PLAN) == a.PLAN_BLOB, 'plan identity mismatch')
        for item in model['manifests']:
            require(a.blob(sdk / item['path']) == item['proposedGitBlob'], 'manifest changed: ' + item['path'])
        for spec in model['locks']:
            if spec['path'] not in paths:
                require(a.blob(sdk / spec['path']) == spec['baselineGitBlob'], 'unreached lock changed: ' + spec['path'])
    model = a.read_json(sdk / a.PLAN)
    require(model['schema'] == 'swift-mcp-sec04-shipping-graph-plan-v1' and len(model['locks']) == 6,
            'unexpected plan inventory')
    source_check()
    summary_path = out / 'summary.json'
    summary_hash = r.digest(summary_path)
    summary = a.read_json(summary_path)
    require(summary['sdk'] == SDK and summary['tree'] == TREE and summary['status'] == 'HOLD' and
            summary['error'] == 'local SDK graph entry missing' and summary['build'] == 'NOT_RUN' and
            summary['runtime'] == 'NOT_RUN' and summary['security_admission'] == 'HOLD' and summary['packages'] == 6 and
            summary['changed_tracked_paths'] == paths and len(summary['resolved']) == 2, 'not the reported Run 001')
    receipts = []
    actual_pins = None
    for i, (path, before_sha, after_sha) in enumerate(LOCKS):
        spec, row = model['locks'][i], summary['resolved'][i]
        require(spec['path'] == row['path'] == path and spec['pinCount'] == 27 and
                row['status'] == ('RESOLUTION_ONLY' if i == 0 else 'HOLD') and
                row['before_sha256'] == before_sha and row['after_sha256'] == after_sha, 'lock receipt mismatch')
        package = (sdk / path).parent
        stage = out / (f'{i+1:02d}-' + ('root' if i == 0 else package.name))
        scratch = stage / 'scratch'
        before, after = stage / 'before.Package.resolved', stage / 'after.Package.resolved'
        require(a.blob(before) == spec['baselineGitBlob'] and r.digest(before) == before_sha and
                r.digest(after) == after_sha and after.read_bytes() == (sdk / path).read_bytes(), 'retained lock bytes mismatch')
        old, actual = a.read_json(before), a.read_json(after)
        ok, delta = a.compare(old, actual, spec)
        require(ok and delta == row['pin_delta'], 'unexpected resolved pin delta')
        common = ['--package-path', str(package), '--scratch-path', str(scratch), '--cache-path', str(out / 'cache')]
        verify_receipt(stage, 'resolve', ['swift', 'package', *common, 'resolve'], r)
        verify_receipt(stage, 'graph', ['swift', 'package', *common, '--disable-automatic-resolution',
                                       'show-dependencies', '--format', 'json'], r)
        count = a.audit(sdk, package, scratch, actual, stage / 'graph.stdout', r, env)
        require(count == 27, 'remote checkout count mismatch')
        if actual_pins is None:
            actual_pins = a.pins(actual)
        else:
            require(a.pins(actual) == actual_pins, 'fixture and root resolved pins differ')
        receipts.append({'path': path, 'status': 'RESOLUTION_ONLY_REAUDITED', 'remote_checkouts': count,
                         'lock_sha256': after_sha, 'pin_delta': delta,
                         'local_sdk_identity': a.local_sdk_identity(sdk) if i else None})
    source_check()
    require(r.digest(summary_path) == summary_hash and all(r.digest(sdk / p) == h for p, _, h in LOCKS),
            'original evidence/source changed during audit')
    import json
    print(json.dumps({'status': 'TWO_OF_SIX_RESOLUTION_AUDITS_PENDING_REVIEW', 'sdk': SDK, 'tree': TREE,
                      'original_summary_sha256': summary_hash, 'resolved': receipts,
                      'remaining_packages': 4, 'build': 'NOT_RUN', 'runtime': 'NOT_RUN',
                      'security_admission': 'HOLD'}, indent=2))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, RuntimeError, KeyError, TypeError, OSError, subprocess.SubprocessError) as error:
        print('HOLD:', str(error), file=sys.stderr)
        sys.exit(1)
