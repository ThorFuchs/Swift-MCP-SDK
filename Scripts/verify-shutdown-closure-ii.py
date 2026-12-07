#!/usr/bin/env python3
"""Verify both private Closure II archives and their extracted run directories."""
import argparse
import collections
import hashlib
import json
import re
import tarfile
from pathlib import Path
import yaml

if not __debug__:
    raise SystemExit('verification must not run with Python assertions disabled')
repo = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--archive-dir', type=Path, required=True)
parser.add_argument('runs', type=Path, nargs=2, metavar='PRIVATE_RUN_DIRECTORY')
args = parser.parse_args()
archives = {
    'debug': ('wave1-closure2-conformance-debug-07317ee.tar.gz', 'a4bb512914e4cc1e1c2fda9e993755e4a0d33022ab06bf5a31f29ec9b906dc3d'),
    'release': ('wave1-closure2-conformance-release-07317ee.tar.gz', '2907bed92471c94f8f93d50c37a91f367ef4e538472ccf2671f4c1506c5f190d'),
}
requirements_hash = 'ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57'
def digest(data): return hashlib.sha256(data).hexdigest()
def read_json(path): return json.loads(path.read_text())
def classify(checks):
    if not isinstance(checks, list) or not checks: return 'HARNESS_ERROR'
    statuses = [c.get('status') for c in checks]
    if any('wire-schema-harness-error' in str(c.get('id')) for c in checks) or any(x not in {'SUCCESS','FAILURE','WARNING','INFO','SKIPPED'} for x in statuses): return 'HARNESS_ERROR'
    if 'FAILURE' in statuses: return 'FAILURE'
    if all(x == 'SKIPPED' for x in statuses): return 'SKIPPED'
    if 'WARNING' in statuses or 'SKIPPED' in statuses: return 'WARNING'
    return 'SUCCESS'

reqbytes = (repo/'Reference/Conformance/requirements/2026-07-28.yaml').read_bytes()
assert digest(reqbytes) == requirements_hash
req = yaml.safe_load(reqbytes)
assert [len(req[x]) for x in ('server','client','not_scored')] == [37,32,20]
baseline = read_json(repo/'Docs/Migration/FirstIntegration/SHUTDOWN-CONFORMANCE-RESULTS.json')
ledger = read_json(repo/'Docs/Migration/FirstIntegration/SHUTDOWN-CLOSURE-II-RESULTS.json')
receipts = {}
for runarg in args.runs:
    root = runarg.resolve()
    m = read_json(root/'run-manifest.json')
    final = read_json(root/'final-summary.json')
    profile = m['configuration']
    assert profile in archives and profile not in receipts
    archive_name, expected_archive = archives[profile]
    assert ledger['private_archives'][profile] == {'name': archive_name, 'sha256': expected_archive}
    archive_path = args.archive_dir/archive_name
    assert digest(archive_path.read_bytes()) == expected_archive
    with tarfile.open(archive_path, 'r:gz') as archive:
        members = archive.getmembers()
        assert all(x.isfile() for x in members)
        names = [x.name for x in members]
        assert len(names) == len(set(names))
        def member(name):
            assert names.count(name) == 1
            return archive.extractfile(name).read()
        archive_receipt = json.loads(member('archive-receipt.json'))
        assert archive_receipt['candidate_commit'] == '07317eece78f15de8556014744905e3261329338'
        assert archive_receipt['candidate_tree'] == '6abe99e6241cba8b55b7adb9b46e36e4e85fc022'
        assert archive_receipt['run_directory'] == root.name
        assert set(archive_receipt['members']) == set(names)-{'archive-receipt.json'}
        for name, expected in archive_receipt['members'].items():
            data = member(name)
            assert digest(data) == expected
            if name.startswith(root.name+'/'):
                relative = Path(name).relative_to(root.name)
                disk = (root/relative).resolve()
                assert disk.is_relative_to(root) and disk.is_file() and digest(disk.read_bytes()) == expected
        archived_run = {name for name in names if name.startswith(root.name+'/')}
        local_run = {root.name+'/'+str(p.relative_to(root)) for p in root.rglob('*') if p.is_file()}
        assert archived_run == local_run
        wrapper = member('wrapper.log').decode('utf-8')
        assert wrapper.splitlines()[0] == f'COMMAND Scripts/conformance.sh all {profile}'
        pattern = rf'^RECEIPT exit=(\d+) reason=completed elapsed=[0-9.]+s directory={re.escape(root.name)} disposition=HOLD$'
        outer = re.findall(pattern, wrapper, re.MULTILINE)
        assert outer == ['1']
    assert m['sdk'] == {'commit':'07317eece78f15de8556014744905e3261329338','tree':'6abe99e6241cba8b55b7adb9b46e36e4e85fc022','tracked_changes':''}
    assert m['requirements']['sha256'] == m['requirements']['official_package_sha256'] == requirements_hash
    assert m['referee']['version'] == '0.2.0-alpha.12' and m['referee']['upstream_commit'] == 'f44482ba17df816d3176962a11cdf36aec9bda00'
    assert len(m['commands']) == 11 and all(c.get('code') == 0 and not c.get('signal') and not c.get('disk_guard') for c in m['commands'])
    commands = [c['command'] for c in m['commands']]
    for c, product in zip(commands[:2], ('SwiftConformanceServer','SwiftConformanceClient')):
        assert Path(c[0]).name == 'swift' and c[1] == 'build' and '--disable-automatic-resolution' in c and c[c.index('-c')+1] == profile and c[c.index('--product')+1] == product
    for c, role in zip(commands[2:4], ('server','client')):
        assert Path(c[0]).name == 'conformance' and c[1] == role and c[c.index('--requirements')+1] == '2026-07-28'
    prior_skills = {(x['leg'],x['scenario']):x for x in baseline['profiles'][profile]['additional_skills']}
    assert len(prior_skills) == 7
    observed_skills = set()
    for c in commands[4:]:
        assert Path(c[0]).name == 'conformance' and '--scenario' in c and '--force' in c and c[c.index('--spec-version')+1] == '2026-07-28'
        observed_skills.add((c[1],c[c.index('--scenario')+1]))
    assert observed_skills == set(prior_skills) and len(commands[4:]) == len(observed_skills)
    assert m['disposition'] == final['disposition'] == 'HOLD' and final['harness_error'] is None and final['admission'] == 'NOT_ASSESSED'
    assert len(m['server_shutdowns']) == 2 and m['server_shutdowns'] == final['server_shutdowns']
    for fixture in m['server_shutdowns']:
        assert fixture['code'] == 0 and not fixture['signal'] and fixture['joined_and_zero']
        assert 'FIXTURE_STOPPED started=2 joined=2 active=0' in (root/fixture['fixture']/'fixture.stderr').read_text()
    counts = {}; matched = set()
    for role in ('server','client'):
        summary = read_json(root/role/'summary.json')
        rows = {x['name']:x for x in summary['results']}
        prior = {x['scenario']:x for x in baseline['profiles'][profile]['scenario_results'][role]}
        expected = [(x,'REQUIRED') for x in req[role]] + [(x['scenario'],'NOT_SCORED') for x in req['not_scored'] if x['leg'] == role]
        assert len(rows) == len(expected) and set(rows) == {x[0] for x in expected}
        counts[role] = collections.Counter()
        for scenario, kind in expected:
            row = rows[scenario]; path = (root/row['path']).resolve()
            assert path.is_relative_to(root) and path.name == 'checks.json'
            assert re.search(re.escape(('server-' if role == 'server' else '')+scenario)+r'-\d{4}-\d\d-\d\dT[^/]+/checks\.json$',str(path))
            assert path not in matched; matched.add(path)
            checks = read_json(path); status = classify(checks)
            assert row['classification'] == kind and row['status'] == status and prior[scenario]['status'] == status and len(checks) == prior[scenario]['checks']
            assert prior[scenario]['wire_schema'] == [{'id':c['id'],'status':c['status']} for c in checks if 'wire-schema' in str(c.get('id'))]
            for field, needle in [('failing_check_ids','FAILURE'),('warning_check_ids','WARNING'),('skipped_check_ids','SKIPPED')]:
                assert prior[scenario][field] == [str(c['id']) for c in checks if c['status'] == needle]
            counts[role][kind+':'+status] += 1
        assert not any(k.startswith('REQUIRED:') and k.split(':')[1] in ('FAILURE','SKIPPED','HARNESS_ERROR') for k in counts[role])
    skills = read_json(root/'extensions/summary.json')['results']
    assert len(skills) == 7 and {(x['leg'],x['scenario']) for x in skills} == set(prior_skills)
    for row in skills:
        path = (root/row['path']).resolve(); assert path.is_relative_to(root) and path not in matched; matched.add(path)
        checks = read_json(path); prior = prior_skills[(row['leg'],row['scenario'])]
        assert classify(checks) == row['status'] == prior['status'] == 'SUCCESS' and len(checks) == prior['checks']
    assert len(matched) == 96 and len(list(root.rglob('checks.json'))) == 96
    receipts[profile] = {'archive':archive_name,'archive_sha256':expected_archive,'official_scenarios':89,'required':69,'additional_skills':7,
        'counts':{k:dict(v) for k,v in counts.items()},'subprocess_exits':11,'fixture_shutdowns':2,
        'runner_disposition':'HOLD','outer_exit_recorded':int(outer[0]),'candidate':m['sdk']['commit'],'run_directory':root.name}
assert set(receipts) == {'debug','release'}
print(json.dumps({'verification':'PASS','profiles':receipts},indent=2,sort_keys=True))
