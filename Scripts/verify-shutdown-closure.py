#!/usr/bin/env python3
import argparse,collections,hashlib,json,re,tarfile
from pathlib import Path
import yaml
ROOT=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description="Verify scoped shutdown and official conformance private archives without publishing their contents")
parser.add_argument("--archive-dir",type=Path,required=True,help="Directory containing the three original private archives")
PRIVATE=parser.parse_args().archive_dir
ARCHIVES={'debug':('shutdown-conformance-full-debug-4ad4591.tar.gz','4182051a38cf70fb83a9e59e76df1b958b8f16d3e9549451bcdf97cb5e2e42a1'),'release':('shutdown-conformance-full-release-4ad4591.tar.gz','f635b9da7826bc976c00ef53849ac4c5a036864394c4044c6f9f68578154369e'),'lifecycle':('http-shutdown-candidate-20261207.tar.gz','4b1c86b55019433c60d69f24dd72316ac3365f7b2bac558a15a945dd42b49609')}
REQUIRED_HASH='ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57'
def digest(data): return hashlib.sha256(data).hexdigest()
def read_member(tf,name):
 members=[m for m in tf.getmembers() if m.isfile() and m.name==name]
 if len(members)!=1: raise ValueError('missing or duplicate archive member')
 return tf.extractfile(members[0]).read()
def classify(checks):
 if not isinstance(checks,list) or not checks:return 'HARNESS_ERROR'
 statuses=[x.get('status') for x in checks]
 if any('wire-schema-harness-error' in str(x.get('id')) for x in checks) or any(x not in {'SUCCESS','FAILURE','WARNING','INFO','SKIPPED'} for x in statuses):return 'HARNESS_ERROR'
 if 'FAILURE' in statuses:return 'FAILURE'
 if all(x=='SKIPPED' for x in statuses):return 'SKIPPED'
 if 'WARNING' in statuses or 'SKIPPED' in statuses:return 'WARNING'
 return 'SUCCESS'
reference=(ROOT/'Reference/Conformance/requirements/2026-07-28.yaml').read_bytes()
assert digest(reference)==REQUIRED_HASH
requirements=yaml.safe_load(reference)
assert [len(requirements[k]) for k in ('server','client','not_scored')]==[37,32,20]
matrix=json.loads((ROOT/'Docs/Migration/FirstIntegration/SHUTDOWN-CONFORMANCE-RESULTS.json').read_text())
verified={}
for profile in ('debug','release'):
 name,sha=ARCHIVES[profile];data=(PRIVATE/name).read_bytes();assert digest(data)==sha
 with tarfile.open(fileobj=__import__('io').BytesIO(data),mode='r:gz') as t:
  manifests=[m for m in t.getmembers() if m.isfile() and m.name.endswith('/run-manifest.json')];assert len(manifests)==1
  prefix=manifests[0].name.rsplit('/',1)[0];m=json.loads(read_member(t,prefix+'/run-manifest.json'));final=json.loads(read_member(t,prefix+'/final-summary.json'))
  assert m['sdk']=={'commit':'4ad459193a23c49481c3b59f0f734ea915041191','tree':'580a0fedbd6eff92363a5ee6ccf98fd5e9e3b737','tracked_changes':''}
  assert m['requirements']['sha256']==REQUIRED_HASH==m['requirements']['official_package_sha256'];assert m['requirements']['git_blob']=='b0c4f8560429e8f4b6c89833cc0b35405bc004ff'
  assert m['referee']['version']=='0.2.0-alpha.12' and m['referee']['upstream_commit']=='f44482ba17df816d3176962a11cdf36aec9bda00'
  assert len(m['commands'])==11 and all(c.get('code')==0 and not c.get('signal') and not c.get('disk_guard') for c in m['commands'])
  commands=[c['command'] for c in m['commands']]
  assert all(Path(c[0]).name=='swift' and c[1]=='build' and '--disable-automatic-resolution' in c and c[c.index('-c')+1]==profile for c in commands[:2])
  assert all(Path(c[0]).name=='conformance' and c[1]==role and '--requirements' in c and c[c.index('--requirements')+1]=='2026-07-28' for c,role in zip(commands[2:4],('server','client')))
  expected_skills={'sep-2640-skills-enumeration','sep-2640-skills-manifest','sep-2640-skills-directory','sep-2640-client-no-prefetch','sep-2640-client-verify-digest','sep-2640-client-verify-size','sep-2640-client-verify-frontmatter'}
  assert all('--scenario' in c and '--force' in c for c in commands[4:]) and {c[c.index('--scenario')+1] for c in commands[4:]}==expected_skills
  assert m.get('server_shutdowns')==final['server_shutdowns']
  wrapper=read_member(t,'rc1-shutdown-conformance-full-'+profile+'.log').decode('utf-8','replace')
  assert 'Conformance HOLD:' in wrapper
  assert m['disposition']==final['disposition']=='HOLD' and final['admission']=='NOT_ASSESSED' and final['harness_error'] is None
  assert len(final['server_shutdowns'])==2
  for sh in final['server_shutdowns']:
   assert sh['code']==0 and not sh['signal'] and sh['joined_and_zero']
   log=read_member(t,prefix+'/'+sh['fixture']+'/fixture.stderr').decode('utf-8','replace')
   assert 'FIXTURE_STOPPED started=2 joined=2 active=0' in log
  members=[x for x in t.getmembers() if x.isfile() and x.name.endswith('/checks.json')];assert len(members)==96
  counts={}; results={};expected_paths=set()
  for role in ('server','client'):
   expected=[(n,'REQUIRED') for n in requirements[role]]+[(n['scenario'],'NOT_SCORED') for n in requirements['not_scored'] if n['leg']==role]
   summary={r['scenario']:r for r in matrix['profiles'][profile]['scenario_results'][role]};assert len(summary)==len(expected)
   counts[role]=collections.Counter()
   for scenario,kind in expected:
    pattern=re.compile('^'+re.escape(prefix+'/'+role+'/results/'+('server-' if role=='server' else '')+scenario)+'-\\d{4}-\\d\\d-\\d\\dT[^/]+/checks\\.json$')
    found=[v for v in members if pattern.fullmatch(v.name)];assert len(found)==1,(profile,role,scenario,len(found));expected_paths.add(found[0].name)
    checks=json.loads(t.extractfile(found[0]).read());status=classify(checks);row=summary[scenario]
    assert row['classification']==kind and row['status']==status and row['checks']==len(checks)
    assert row['wire_schema']==[{'id':c['id'],'status':c['status']} for c in checks if 'wire-schema' in str(c.get('id'))]
    for key,needle in (('failing_check_ids','FAILURE'),('warning_check_ids','WARNING'),('skipped_check_ids','SKIPPED')):assert row[key]==[str(c['id']) for c in checks if c['status']==needle]
    counts[role][kind+':'+status]+=1;results[role+'/'+scenario]=status
   assert not any(k.startswith('REQUIRED:') and k.split(':')[1] in ('FAILURE','SKIPPED','HARNESS_ERROR') for k in counts[role])
  skills=matrix['profiles'][profile]['additional_skills'];assert len(skills)==7
  for row in skills:
   pathpat=prefix+'/extensions/'+row['leg']+'/'+row['scenario']+'/results/'
   found=[v for v in members if v.name.startswith(pathpat)];assert len(found)==1;expected_paths.add(found[0].name)
   checks=json.loads(t.extractfile(found[0]).read());assert classify(checks)==row['status']=='SUCCESS' and row['checks']==len(checks)
  assert len(expected_paths)==96
  assert sum(v for c in counts.values() for k,v in c.items() if k=='NOT_SCORED:FAILURE')==6
  assert sum(v for c in counts.values() for k,v in c.items() if k=='NOT_SCORED:SKIPPED')==1
  verified[profile]={'archive_sha256':sha,'required':69,'official_total':89,'additional_skills':7,'counts':{k:dict(v) for k,v in counts.items()},'subprocess_exits':11,'fixture_shutdowns':2,'runner_disposition':'HOLD','runner_exit':'reported 1; not independently recorded in archived wrapper log'}
name,sha=ARCHIVES['lifecycle'];raw=(PRIVATE/name).read_bytes();assert digest(raw)==sha
with tarfile.open(fileobj=__import__('io').BytesIO(raw),mode='r:gz') as t:
 red=read_member(t,'rc1-shutdown-red-attempt1.log').decode('utf-8','replace');green=read_member(t,'rc1-shutdown-candidate-qualification.log').decode('utf-8','replace');r=json.loads(read_member(t,'rc1-shutdown-candidate-receipt.json'))
 assert r['red_commit']=='834125f8728ec9c07b2ed7743c47fbc0505dcdc3' and r['red_exit']==1
 assert 'nativeHTTPRegularShutdownDoesNotLogAcceptCancellation' in red and 'Expectation failed:' in red and 'Waiting on child channel: CancellationError' in red and 'failed after' in red
 assert r['candidate_commit']=='dd347169bd96f38efc52521bd45704148d4d8bfd' and r['qualification_exit']==0
 assert 'Test run with 18 tests in 2 suites passed' in green and 'nativeHTTPRegularShutdownDoesNotLogAcceptCancellation() passed' in green
 expected={'nativeHTTPRegularShutdownDoesNotLogAcceptCancellation','nativeHTTPShutdownWithPartialInputIsBounded','nativeHTTPRepeatedShutdownClosesIdleKeepAliveConnections','nativeHTTPShutdownCancelsProviderAndClosesAcceptedSocket','nativeHTTPSubscriptionShutdownUsesD02CompleteThenClose','nativeTLSShutdownCancelsPendingVerifierAndJoinsConnection','nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals','nativeHTTPConnectionCeilingRejectsOvershootAndRecovers','nativeHTTPPeerDisconnectCancelsWithoutProviderCompletion','nativeHTTPParentTaskCancellationJoinsProviderAndSocket','nativeHTTPBindFailurePreservesExistingListener','nativeHTTPShutdownClosesOnlyOwnedSubscriptionsOnSharedCore','nativeHTTPBufferedPipelineDoesNotSignalPeerClosure','nativeHTTPRepeatedFINReleasesOwnersAndRecovers','boundReadinessClosesAcceptedSubscriptionChannelsAndListener','embeddedCancellationJoinsListenerAndCooperativeActiveProvider','ownedNIOTSListenerServesHTTPAndTLSAndJoins','nativeHTTPSSEQuietStreamDisconnectCancelsSubscription'}
 assert set(re.findall(r'Test ([A-Za-z]\w*)\(',green))==expected
 assert 'nativeHTTPSTaskNotificationsIsolateAuthenticatedPrincipals() passed' in green and 'nativeTLSShutdownCancelsPendingVerifierAndJoinsConnection() passed' in green
 verified['lifecycle']={'archive_sha256':sha,'red':'verified expected failure','green':'verified 18 tests in two suites','retained_parent_cancellation_log':'Waiting on child channel: CancellationError' in green}
print(json.dumps({'verification':'PASS','profiles':verified},indent=2,sort_keys=True))
