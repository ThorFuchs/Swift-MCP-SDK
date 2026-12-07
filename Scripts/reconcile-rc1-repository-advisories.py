#!/usr/bin/env python3
"""Reconcile a recorded repository-advisory collection against an exact SwiftPM lock."""
import argparse
import hashlib
import json
import re
from pathlib import Path
from rc1_advisory_matching import canonical_repository, match_feed

p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--lock',type=Path,required=True)
p.add_argument('--feeds',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
p.add_argument('--sdk-commit',required=True)
p.add_argument('--sdk-tree',required=True)
a=p.parse_args()
if not all(re.fullmatch(r'[0-9a-f]{40}',x) for x in (a.sdk_commit,a.sdk_tree)):raise SystemExit('invalid source identity')
lock_bytes=a.lock.read_bytes();pins=json.loads(lock_bytes)['pins'];receipt=json.loads((a.feeds/'receipt.json').read_bytes())
rows=receipt['results'];by_name={r['identity']:r for r in rows}
if len(by_name)!=len(rows) or set(by_name)!={p['identity'] for p in pins}:raise SystemExit('feed identity inventory mismatch')
results=[]
for pin in pins:
 ident=pin['identity'];row=by_name[ident]
 if canonical_repository(row['location'])!=canonical_repository(pin['location']):raise SystemExit('repository identity mismatch: '+ident)
 expected='repos/'+canonical_repository(pin['location']).removeprefix('github.com/')+'/security-advisories?per_page=100'
 if row.get('endpoint','').lower()!=expected:raise SystemExit('repository endpoint mismatch: '+ident)
 source={'identity':ident,'repository':canonical_repository(pin['location']),'status':row['status'],'endpoint':row.get('endpoint'),'sha256':row.get('sha256')}
 if row['status']!='COMPLETE':results.append({'source':source,'finding':'RETRIEVAL_INCOMPLETE'});continue
 raw=(a.feeds/(ident+'.json')).read_bytes()
 if hashlib.sha256(raw).hexdigest()!=row['sha256']:raise SystemExit('feed digest mismatch: '+ident)
 results.append({'source':source,'finding':'RETRIEVED_NOT_SECURITY_CLEARANCE','advisories':match_feed(pins,json.loads(raw),'repository',ident)})
out={'schema':'swift-mcp-rc1-repository-advisory-review-v1','source_identity_assertion':{'commit':a.sdk_commit,'tree':a.sdk_tree,'verification':'CALLER_REPORTED_NOT_INDEPENDENTLY_VERIFIED'},
 'root_lock_sha256':hashlib.sha256(lock_bytes).hexdigest(),'retrieved_utc':receipt['retrieved_utc'],'repository_count':len(pins),'results':results,
 'scope':'Only recorded repository-owned published advisory feeds and Swift ecosystem identifiers; native components, global feeds, missing identities, unsupported ranges and reachability require separate review.'}
with a.output.open('x') as f:json.dump(out,f,indent=2,sort_keys=True);f.write('\n')
print(json.dumps({'repositories':len(results),'complete':sum(x['source']['status']=='COMPLETE' for x in results),'sha256':hashlib.sha256(a.output.read_bytes()).hexdigest()}))
