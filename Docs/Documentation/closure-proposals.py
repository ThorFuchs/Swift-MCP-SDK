import collections, hashlib, json
from pathlib import Path
root=Path(__file__).resolve().parent
source=root/'coverage.json'; raw=source.read_bytes(); data=json.loads(raw)
changes={('MCPHTTPClient',('HTTPClientAuthorizing','handleChallenge(_:)')):('documented','partial','False is an ordinary no-retry outcome.','Sources/MCPHTTPClient/HTTPClientTransport.swift:67'),('MCPInProcess',('InProcessSession','mirrorsToolParameters')):('documented','partial','The inherited summary does not explicitly state the default false value; presentation remains unverified.','Sources/MCPClient/ClientTransport.swift:33'),('MCPHTTPClient',('HTTPAuthorizationChallenge','sentAuthorization')):('partial','contradictory','An Authorization value from headers() can be sent without being captured here.','Sources/MCPHTTPClient/HTTPClientTransport.swift:54'),('MCPHTTPClient',('HTTPClientTransport',)):('partial','contradictory','A logical exchange may make subsequent POSTs for 401 and 403 challenges.','Sources/MCPHTTPClient/HTTPClientTransport.swift:45')}
rows=[]; found=set(); totals=collections.Counter(); baseline=collections.Counter()
for x in data['symbols']:
 key=(x['module'],tuple(x['path'])); old=x['classification']; new=old
 if key in changes:
  a,new,why,sourcepath=changes[key]; assert old==a and key not in found; found.add(key)
  evidence={'reason':why,'source':sourcepath,'review':'closure-independent-review.md'}
 else: evidence=None
 baseline[old]+=1; totals[new]+=1
 rows.append({'module':x['module'],'precise_identifier':x['precise_identifier'],'baseline_classification':old,'proposed_classification':new,'proposal':evidence})
assert found==set(changes)
assert baseline=={'documented':5,'partial':777,'missing':1769,'contradictory':8}
assert totals=={'documented':3,'partial':777,'missing':1769,'contradictory':10}
out={'status':'PROPOSED_NOT_OWNER_ACCEPTED','source_commit':data['source_commit'],'source_tree':data['source_tree'],'historical_coverage_sha256':hashlib.sha256(raw).hexdigest(),'baseline_counts':dict(baseline),'proposed_counts':dict(totals),'symbols':rows}
print(json.dumps(out,indent=2,ensure_ascii=False))
