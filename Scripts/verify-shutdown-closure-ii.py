#!/usr/bin/env python3
import collections,hashlib,json,re,sys
from pathlib import Path
import yaml
repo=Path(__file__).resolve().parents[1]
if len(sys.argv)<2: raise SystemExit('usage: verify-shutdown-closure-ii.py PRIVATE_RUN_DIRECTORY [PRIVATE_RUN_DIRECTORY ...]')
reqbytes=(repo/'Reference/Conformance/requirements/2026-07-28.yaml').read_bytes()
assert hashlib.sha256(reqbytes).hexdigest()=='ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57'
req=yaml.safe_load(reqbytes); baseline=json.loads((repo/'Docs/Migration/FirstIntegration/SHUTDOWN-CONFORMANCE-RESULTS.json').read_text())
assert [len(req[x]) for x in ('server','client','not_scored')]==[37,32,20]

def classify(checks):
 if not isinstance(checks,list) or not checks:return 'HARNESS_ERROR'
 statuses=[c.get('status') for c in checks]
 if any('wire-schema-harness-error' in str(c.get('id')) for c in checks) or any(x not in {'SUCCESS','FAILURE','WARNING','INFO','SKIPPED'} for x in statuses):return 'HARNESS_ERROR'
 if 'FAILURE' in statuses:return 'FAILURE'
 if all(x=='SKIPPED' for x in statuses):return 'SKIPPED'
 if 'WARNING' in statuses or 'SKIPPED' in statuses:return 'WARNING'
 return 'SUCCESS'

receipts={}
for runarg in sys.argv[1:]:
 root=Path(runarg).resolve();m=json.loads((root/'run-manifest.json').read_text());final=json.loads((root/'final-summary.json').read_text());profile=m['configuration'];assert profile in ('debug','release') and profile not in receipts
 assert m['sdk']=={'commit':'07317eece78f15de8556014744905e3261329338','tree':'6abe99e6241cba8b55b7adb9b46e36e4e85fc022','tracked_changes':''}
 assert m['requirements']['sha256']==m['requirements']['official_package_sha256']=='ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57'
 assert m['referee']['version']=='0.2.0-alpha.12' and m['referee']['upstream_commit']=='f44482ba17df816d3176962a11cdf36aec9bda00'
 assert len(m['commands'])==11 and all(c.get('code')==0 and not c.get('signal') and not c.get('disk_guard') for c in m['commands'])
 commands=[c['command'] for c in m['commands']]
 assert all(Path(c[0]).name=='swift' and c[1]=='build' and '--disable-automatic-resolution' in c and c[c.index('-c')+1]==profile for c in commands[:2])
 assert all(Path(c[0]).name=='conformance' and c[1]==role and '--requirements' in c and c[c.index('--requirements')+1]=='2026-07-28' for c,role in zip(commands[2:4],('server','client')))
 assert all('--scenario' in c and '--force' in c for c in commands[4:])
 assert m['disposition']==final['disposition']=='HOLD' and final['harness_error'] is None and final['admission']=='NOT_ASSESSED'
 assert len(m['server_shutdowns'])==2 and all(x['code']==0 and not x['signal'] and x['joined_and_zero'] for x in m['server_shutdowns'])
 for fixture in m['server_shutdowns']:
  log=(root/fixture['fixture']/'fixture.stderr').read_text();assert 'FIXTURE_STOPPED started=2 joined=2 active=0' in log
 counts={};matched=set()
 for role in ('server','client'):
  summary=json.loads((root/role/'summary.json').read_text());rows={x['name']:x for x in summary['results']};prior={x['scenario']:x for x in baseline['profiles'][profile]['scenario_results'][role]}
  expected=[(x,'REQUIRED') for x in req[role]]+[(x['scenario'],'NOT_SCORED') for x in req['not_scored'] if x['leg']==role]
  assert len(rows)==len(expected) and set(rows)=={x[0] for x in expected};counts[role]=collections.Counter()
  for name,kind in expected:
   row=rows[name];path=(root/row['path']).resolve();assert path.is_relative_to(root) and path.name=='checks.json';assert re.search(re.escape(('server-' if role=='server' else '')+name)+r'-\d{4}-\d\d-\d\dT[^/]+/checks\.json$',str(path))
   assert path not in matched;matched.add(path);checks=json.loads(path.read_text());status=classify(checks)
   assert row['classification']==kind and row['status']==status and prior[name]['status']==status and len(checks)==prior[name]['checks']
   assert prior[name]['wire_schema']==[{'id':c['id'],'status':c['status']} for c in checks if 'wire-schema' in str(c.get('id'))]
   for field,statusname in [('failing_check_ids','FAILURE'),('warning_check_ids','WARNING'),('skipped_check_ids','SKIPPED')]:assert prior[name][field]==[str(c['id']) for c in checks if c['status']==statusname]
   counts[role][kind+':'+status]+=1
  assert not any(k.startswith('REQUIRED:') and k.split(':')[1] in ('FAILURE','SKIPPED','HARNESS_ERROR') for k in counts[role])
 skills=json.loads((root/'extensions/summary.json').read_text())['results'];assert len(skills)==7
 prior_skills={(x['leg'],x['scenario']):x for x in baseline['profiles'][profile]['additional_skills']};assert {(x['leg'],x['scenario']) for x in skills}==set(prior_skills)
 for row in skills:
  path=(root/row['path']).resolve();assert path.is_relative_to(root) and path not in matched;matched.add(path)
  checks=json.loads(path.read_text());prior_row=prior_skills[(row['leg'],row['scenario'])]
  assert classify(checks)==row['status']==prior_row['status']=='SUCCESS' and len(checks)==prior_row['checks']
 assert len(matched)==96 and len(list(root.rglob('checks.json')))==96
 receipts[profile]={'official_scenarios':89,'required':69,'additional_skills':len(skills),'counts':{k:dict(v) for k,v in counts.items()},'subprocess_exits':11,'fixture_shutdowns':2,'runner_disposition':'HOLD','candidate':m['sdk']['commit'],'run_directory':root.name}
print(json.dumps({'verification':'PASS','profiles':receipts},indent=2,sort_keys=True))
