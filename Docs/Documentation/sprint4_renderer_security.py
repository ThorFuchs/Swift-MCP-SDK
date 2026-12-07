import argparse, json, pathlib, re, hashlib, collections
parser=argparse.ArgumentParser(description='Build a conservative renderer security inventory from retained npm, lock, webpack and GHSA evidence.')
for option in ('audit','lock','package','bundle-report','advisories'): parser.add_argument('--'+option, type=pathlib.Path, required=True)
parser.add_argument('--scope', default='webpack report-json for skip-link-only candidate; later label-only candidate uses the same lock but its chunk presence has not been separately established')
args=parser.parse_args()
audit=json.loads(args.audit.read_text());lock=json.loads(args.lock.read_text());pkg=json.loads(args.package.read_text());stats=json.loads(args.bundle_report.read_text());meta=json.loads(args.advisories.read_text())
rx=re.compile(r'(?:^|/)node_modules/((?:@[^/]+/)?[^/!?#]+)')
bundled=collections.defaultdict(set); loaders=collections.defaultdict(set)
def walk(ms,parent_chunks=()):
 for m in ms or []:
  chunks=m.get('chunks') or parent_chunks
  ident=m.get('identifier') or ''; resource=m.get('nameForCondition') or ''
  if chunks:
   for name in rx.findall(resource): bundled[name].add(resource.split('/node_modules/')[-1].split('?')[0])
   for segment in ident.split('!')[:-1]:
    for name in rx.findall(segment):loaders[name].add(segment.split('/node_modules/')[-1].split('?')[0])
  walk(m.get('modules'),chunks)
walk(stats['modules'])
rows=[]
for name,v in sorted(audit['vulnerabilities'].items()):
 nodes=[]
 for path in v.get('nodes',[]):
  d=lock.get('packages',{}).get(path,{})
  nodes.append({'lock_path':path,'resolved_version':d.get('version'),'has_install_script':bool(d.get('hasInstallScript'))})
 advisories=[]
 for item in v.get('via',[]):
  if not isinstance(item,dict):continue
  ghsa=item.get('url','').rsplit('/',1)[-1]; record=meta['advisories'].get(ghsa) or {}; vals=record.get('vulnerabilities',{}).get('nodes',[])
  matching=[{'range':n['vulnerableVersionRange'],'first_patched':(n.get('firstPatchedVersion') or {}).get('identifier')} for n in vals if n.get('package',{}).get('name')==name]
  advisories.append({'ghsa':ghsa,'title':item.get('title'),'severity':item.get('severity'),'reported_range':item.get('range'),'matching_npm_patch_ranges':matching,'metadata_truncated':record.get('vulnerabilities',{}).get('pageInfo',{}).get('hasNextPage')})
 direct='direct-dependency' if name in pkg.get('dependencies',{}) else 'direct-devDependency' if name in pkg.get('devDependencies',{}) else 'transitive'
 rows.append({'package':name,'audit_severity':v['severity'],'relationship':direct,'nodes':nodes,'audit_fix_available':v.get('fixAvailable'), 'advisories':advisories,'via_packages':[i for i in v.get('via',[]) if isinstance(i,str)],'bundle_resource_evidence':sorted(bundled.get(name,[])),'webpack_loader_evidence':sorted(loaders.get(name,[])),'build_time_execution':'observed as webpack loader' if name in loaders else 'not established; transitive build or test execution remains possible','lifecycle_exposure':'npm ci --ignore-scripts; scripts were not executed during installation','browser_presence':'resource appears in generated webpack chunks' if name in bundled else 'not observed as a browser resource in this bundle report; absence is not a reachability proof','reachable_vulnerable_function':'NOT_ASSESSED; bundle or dependency presence is not proof of exploitability','upgrade_compatibility':'NOT_ASSESSED; requires owner-reviewed locked update and full rebuild/regression','disposition':'HOLD pending tooling security review'})
result={'status':'REVIEW_REQUIRED_PUBLICATION_HOLD','source_commit':'c215689a67cec9742b7253befbd650b0d47973ea','audit_source_sha256':hashlib.sha256(args.audit.read_bytes()).hexdigest(),'lock_sha256':hashlib.sha256(args.lock.read_bytes()).hexdigest(),'bundle_report_sha256':hashlib.sha256(args.bundle_report.read_bytes()).hexdigest(),'bundle_report_scope':args.scope,'advisory_metadata_failures':meta['failures'],'counts':audit['metadata']['vulnerabilities'],'packages':rows}
print(json.dumps(result,indent=2))
