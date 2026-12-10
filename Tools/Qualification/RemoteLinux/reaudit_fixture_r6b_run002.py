#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only R6B Run 002 replay of the exact archived fixture graph/source audit."""
import json
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rc1_diagnostic as r
import run_fixture_r6b as q

EXPECTED_R2_BLOB = '366ea49f0df8bfa34b260044759429ba37edc969'
OLD_RUN = Path('/workspaces/rc1-p05-fixture-r6b-002')
STAGES = ('fixture-staged-resolve', 'fixture-graph')


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def read_receipt(run, stage, command):
    receipt = q.read_json(run / (stage + '.json'))
    require(receipt['stage'] == stage and receipt['command'] == command
            and receipt['exit'] == 0 and receipt['reason'] == 'completed'
            and receipt['cleanup'] == 'JOINED' and receipt['error_type'] is None,
            'invalid archived stage receipt: ' + stage)
    for suffix in ('stdout', 'stderr'):
        require(q.sha256(run / (stage + '.' + suffix)) == receipt[suffix + '_sha256'],
                'archived output hash mismatch: ' + stage + '.' + suffix)


def main():
    require(q.gitblob((HERE / 'run_fixture_r6b.py').read_bytes()) == EXPECTED_R2_BLOB,
            'incorrect R6B-R2 auditor source')
    require(OLD_RUN.is_dir() and not OLD_RUN.is_symlink(), 'archived run missing')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8',
           'LC_ALL': 'C.UTF-8', 'GIT_TERMINAL_PROMPT': '0', 'GIT_OPTIONAL_LOCKS': '0',
           'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1'}
    r.SDK, r.TREE, r.LOCK = q.SDK_HEAD, q.SDK_TREE, q.LOCK
    r.exact_source(q.SDK, env)
    root_lock = q.read_json(q.SDK / 'Package.resolved')
    require(len(q.pinned(root_lock)) == 27, 'wrong root pin count')
    original_summary = q.read_json(OLD_RUN / 'summary.json')
    require(original_summary['status'] == 'HOLD' and
            original_summary['sdk'] == q.SDK_HEAD and
            original_summary['tree'] == q.SDK_TREE and
            original_summary['root_lock_sha256'] == q.LOCK and
            original_summary['staging_lock'] == 'IDENTICAL_27_REMOTE_PINS' and
            original_summary['error'] == 'unexpected local workspace entry' and
            original_summary['historical_receipts_unchanged'] is True and
            set(original_summary['stages']) == set(STAGES),
            'archived Run 002 summary identity mismatch')
    watch = [OLD_RUN / 'summary.json', OLD_RUN / 'preflight.json',
             Path(str(OLD_RUN) + '.driver.log')]
    for name in STAGES:
        watch += [OLD_RUN / (name + suffix) for suffix in ('.json', '.stdout', '.stderr')]
    for key in ('fixture',):  # Run 002 stopped before example staging
        stage = OLD_RUN / 'packages' / key
        watch += [stage / 'Package.swift', stage / 'Package.resolved',
                  OLD_RUN / 'scratch' / key / 'workspace-state.json']
    before = {str(path): q.sha256(path) for path in watch}
    for name, spec in (('fixture', q.PACKAGES['fixture']),):
        package = OLD_RUN / 'packages' / name
        scratch = OLD_RUN / 'scratch' / name
        common = ['--package-path', str(package), '--scratch-path', str(scratch),
                  '--cache-path', str(OLD_RUN / 'cache')]
        read_receipt(OLD_RUN, 'fixture-staged-resolve',
                     ['swift', 'package', *common, '--force-resolved-versions', 'resolve'])
        read_receipt(OLD_RUN, 'fixture-graph',
                     ['swift', 'package', *common, '--disable-automatic-resolution',
                      'show-dependencies', '--format', 'json'])
        source = q.SDK / spec['path']
        require((package / 'Package.swift').read_text() ==
                q.staged_manifest((source / 'Package.swift').read_text(), spec['old_rel'], q.SDK),
                'archive staged manifest differs from exact source')
        originals = sorted((source / 'Sources').rglob('*.swift'))
        archived = sorted((package / 'Sources').rglob('*.swift'))
        require({str(p.relative_to(source)) for p in originals} ==
                {str(p.relative_to(package)) for p in archived},
                'archived source inventory mismatch')
        for path in originals:
            require(q.sha256(path) == q.sha256(package / path.relative_to(source)),
                    'archived Swift source differs: ' + str(path))
        pin_status = q.compare_staged_lock(root_lock, q.read_json(package / 'Package.resolved'))
        audit = q.audit_staged_graph(q.read_json(OLD_RUN / 'fixture-graph.stdout'),
                                      q.read_json(scratch / 'workspace-state.json'),
                                      root_lock, q.SDK, package, scratch, r, env)
        require(pin_status == 'IDENTICAL_27_REMOTE_PINS' and
                audit == 'MATCH_LOCAL_SDK_AND_27_REMOTE_LOCKED_CHECKOUTS',
                'archived graph audit not admitted')
    after = {str(path): q.sha256(path) for path in watch}
    require(before == after, 'historical input changed during read-only re-audit')
    r.exact_source(q.SDK, env)
    print(json.dumps({'status': 'READ_ONLY_R6B002_GRAPH_AUDIT_PENDING_INDEPENDENT_REVIEW',
                      'sdk': q.SDK_HEAD, 'original_status': 'HOLD',
                      'original_error': 'unexpected local workspace entry',
                      'remote_pins': pin_status, 'audited_graph': audit,
                      'stage_receipts_verified': len(STAGES),
                      'source_files_verified': len(originals),
                      'archived_files_unchanged': len(watch)}, indent=2))


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, ValueError, OSError, subprocess.SubprocessError, KeyError) as e:
        print('HOLD:', type(e).__name__, str(e), file=sys.stderr)
        sys.exit(1)
