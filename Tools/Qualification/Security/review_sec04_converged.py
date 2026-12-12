#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only local v4 return-envelope verification; no resolution or admission."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
from resolve_sec04_converged import PLAN, PLAN_BLOB, CONTRACT_BLOB, V4_BLOB, blob, read_json
from sec04_contract import require, pins
from sec04_graph_v4 import compare_v4, expected_lock, seed_bytes, origin_evidence


def digest(path):
    require(path.is_file() and not path.is_symlink(), 'missing or nonregular artifact: ' + str(path))
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify_stage(sdk, run, index, spec, row, summary, canonical):
    path = spec['path']
    package = (sdk/path).parent
    stage = run/(f'{index:02d}-' + ('root' if package == sdk else package.name))
    require(row['path'] == path and row['status'] == 'RESOLUTION_ONLY', 'row not completed: ' + path)
    require(row['resolution_mode'] == spec['resolutionMode'] and
            row['baseline_pin_count'] == spec['pinCount'] and
            row['target_pin_count'] == spec['targetPinCount'], 'row mode/count mismatch: ' + path)
    before_path, after_path = stage/'before.Package.resolved', stage/'after.Package.resolved'
    require(blob(before_path) == spec['baselineGitBlob'], 'before blob mismatch: ' + path)
    before, after = read_json(before_path), read_json(after_path)
    require(digest(before_path) == row['before_sha256'] and
            digest(after_path) == row['after_sha256'] == summary['final_lock_sha256'][path] == digest(sdk/path),
            'lock digest mismatch: ' + path)
    ok, delta = compare_v4(before, after, spec)
    require(ok and delta == row['pin_delta'] and pins(after) == canonical,
            'pin comparison mismatch: ' + path)
    manifest = package/'Package.swift'
    digest(manifest)
    require(not list(package.glob('Package@swift-*.swift')), 'alternate manifest unsupported: ' + path)
    manifest_bytes = manifest.read_bytes()
    require(row['verified_remote_checkouts'] == spec['targetPinCount'], 'checkout count mismatch: ' + path)
    seed = stage/'seed.Package.resolved'
    seed_hash = None
    seed_data = None
    if spec['resolutionMode'] == 'CANONICAL_ROOT_SEEDED':
        seed_hash = digest(seed)
        seed_data = seed.read_bytes()
        require(seed_hash == row['seed_sha256'] and seed_data == seed_bytes(before, spec, canonical, manifest_bytes),
                'seed mismatch: ' + path)
        require(row['seed_origin_hash_source'] == 'HARNESS_COMPUTED' and
                row['seed_origin_hash'] == digest(manifest), 'seed origin receipt mismatch: ' + path)
    else:
        require(not seed.exists() and not seed.is_symlink() and
                not ({'seed_sha256', 'seed_origin_hash_source', 'seed_origin_hash'} & row.keys()),
                'unexpected seed: ' + path)
    origin = origin_evidence(after_path.read_bytes(), manifest_bytes, seed_data)
    require(row['origin_evidence'] == origin, 'origin evidence mismatch: ' + path)
    common = ['swift', 'package', '--package-path', str(package), '--scratch-path', str(stage/'scratch'),
              '--cache-path', str(run/'cache')]
    commands = {'resolve': common + ['resolve'],
                'graph': common + ['--disable-automatic-resolution', 'show-dependencies', '--format', 'json']}
    receipts = {}
    for name, command in commands.items():
        receipt_path = stage/(name+'.json')
        receipt = read_json(receipt_path)
        require(receipt['stage'] == name and receipt['command'] == command and receipt['exit'] == 0 and
                receipt['reason'] == 'completed' and receipt['cleanup'] == 'JOINED', 'invalid process receipt: ' + path + ' ' + name)
        for stream in ('stdout', 'stderr'):
            require(digest(stage/(name+'.'+stream)) == receipt[stream+'_sha256'], 'process stream hash mismatch')
        receipts[name] = digest(receipt_path)
    return {'path':path, 'mode':row['resolution_mode'], 'pins':len(pins(after)),
            'before_sha256':digest(before_path), 'seed_sha256':seed_hash, 'after_sha256':digest(after_path),
            'origin_evidence':origin, 'process_receipts_sha256':receipts, 'graph_sha256':digest(stage/'graph.stdout'),
            'workspace_state_sha256':digest(stage/'scratch'/'workspace-state.json')}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk', required=True, type=Path)
    parser.add_argument('--run-dir', required=True, type=Path)
    parser.add_argument('--commit', required=True)
    parser.add_argument('--tree', required=True)
    parser.add_argument('--driver-exit', required=True, type=Path)
    args = parser.parse_args()
    report = {'candidate':args.commit, 'tree':args.tree, 'status':'HOLD_OR_INCOMPLETE',
              'security_admission':'HOLD', 'rc1_admission':'HOLD', 'verified':[]}
    try:
        sdk, run = args.sdk.resolve(strict=True), args.run_dir.resolve(strict=True)
        require(sdk == args.sdk and run == args.run_dir and sdk != run and
                sdk not in run.parents and run not in sdk.parents, 'source/evidence path mismatch')
        summary = read_json(run/'summary.json')
        report.update({'summary_sha256':digest(run/'summary.json'), 'resolver_status':summary.get('status'),
                       'active_stage':summary.get('active_stage'), 'active_package':summary.get('active_package'),
                       'resolver_error':summary.get('error'), 'observed_rows':len(summary.get('resolved', []))})
        require(summary['sdk'] == args.commit and summary['tree'] == args.tree, 'summary source mismatch')
        require(summary['status'] == 'RESOLUTION_ONLY_PENDING_REVIEW', 'resolver did not reach success terminal')
        digest(args.driver_exit)
        require(args.driver_exit.read_bytes().strip() == b'0', 'driver exit not successful')
        require(summary['build'] == 'NOT_RUN' and summary['runtime'] == 'NOT_RUN' and
                summary['security_admission'] == 'HOLD' and summary['plan_blob'] == PLAN_BLOB,
                'summary scope/plan mismatch')
        def git(*parts):
            return subprocess.check_output(['git', '--no-optional-locks', '-C', str(sdk), *parts],
                                           text=True, timeout=30).strip()
        require(git('rev-parse', '--show-toplevel') == str(sdk) and git('rev-parse','HEAD') == args.commit and
                git('rev-parse','HEAD^{tree}') == args.tree, 'source identity mismatch')
        here = Path(__file__).resolve().parent
        require(here == sdk/'Tools/Qualification/Security' and
                blob(here/'sec04_contract.py') == CONTRACT_BLOB and blob(here/'sec04_graph_v4.py') == V4_BLOB and
                blob(sdk/PLAN) == PLAN_BLOB, 'review input blob mismatch')
        plan = read_json(sdk/PLAN)
        specs = plan['locks']
        require(plan['schema'] == 'swift-mcp-sec04-converged-graph-plan-v4' and
                plan['seedOriginPolicy'] == 'SINGLE_ROOT_MANIFEST_SHA256_HARNESS_COMPUTED' and len(specs) == 6 and
                len(summary['resolved']) == 6 and sum(s['pinCount'] for s in specs) == 134 and
                all(s['targetPinCount'] == 27 for s in specs), 'six-package inventory mismatch')
        paths = {s['path'] for s in specs}
        require(len(paths) == 6 and set(summary['changed_tracked_paths']) == paths and
                set(summary['final_lock_sha256']) == paths and set(git('diff','--name-only','HEAD').splitlines()) == paths and
                not git('ls-files','--others','--exclude-standard'), 'tracked source delta mismatch')
        for m in plan['manifests']:
            require(blob(sdk/m['path']) == m['proposedGitBlob'], 'manifest changed: ' + m['path'])
        require(specs[0]['path'] == 'Package.resolved', 'root order mismatch')
        root_before = read_json(run/'01-root'/'before.Package.resolved')
        canonical = pins(expected_lock(root_before, specs[0]))
        require(canonical['swift-json']['state'] == {'version':plan['swiftJSON']['version'],
                'revision':plan['swiftJSON']['revision']}, 'Swift-JSON pin mismatch')
        for i, (spec, row) in enumerate(zip(specs, summary['resolved']), 1):
            report['verified'].append(verify_stage(sdk, run, i, spec, row, summary, canonical))
        require(sum(row['pins'] for row in report['verified']) == 162 and
                sum(row['seed_sha256'] is not None for row in report['verified']) == 2, 'target/seed count mismatch')
        report['status'] = 'LOCAL_RETURN_ENVELOPE_MATCH_PENDING_INDEPENDENT_REVIEW'
        report['target_pin_records'] = 162
        report['process_receipts'] = 12
        report['seeded_packages'] = 2
    except (OSError, ValueError, KeyError, TypeError, IndexError, subprocess.SubprocessError) as error:
        report['review_error'] = str(error)
    print(json.dumps(report, indent=2))
    print('Local envelope verification only; raw evidence, actual checkout audit replay and admission require separate review.', file=sys.stderr)
    return 0 if report['status'] == 'LOCAL_RETURN_ENVELOPE_MATCH_PENDING_INDEPENDENT_REVIEW' else 1


if __name__ == '__main__':
    sys.exit(main())
