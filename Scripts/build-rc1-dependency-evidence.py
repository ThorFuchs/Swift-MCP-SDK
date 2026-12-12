#!/usr/bin/env python3
"""Build a scoped SwiftPM SBOM and advisory/notice inventory from recorded evidence."""
import argparse
import datetime
import hashlib
import json
import re
import subprocess
from collections import defaultdict
from pathlib import Path
from urllib.parse import quote, urlsplit

import jsonschema
from referencing import Registry, Resource
from rc1_advisory_matching import match_feed

if not __debug__:
    raise SystemExit('evidence generation must not run with Python assertions disabled')
repo = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--run-dir', type=Path, required=True)
parser.add_argument('--advisories', type=Path, required=True)
parser.add_argument('--unreviewed-advisories', type=Path)
parser.add_argument('--repository-advisories', action='append', nargs=2, metavar=('LOCKED_IDENTITY','JSON_FILE'), default=[])
parser.add_argument('--schema-dir', type=Path, required=True)
parser.add_argument('--output-dir', type=Path, required=True)
args = parser.parse_args()
sha = lambda data: hashlib.sha256(data).hexdigest()
load = lambda path: json.loads(path.read_text())
manifest = load(args.run_dir/'run-manifest.json')
assert manifest['sdk'] == {'commit':'07317eece78f15de8556014744905e3261329338','tree':'6abe99e6241cba8b55b7adb9b46e36e4e85fc022','tracked_changes':''}
graphfile = args.run_dir/'root-dependency-graph.json'
assert sha(graphfile.read_bytes()) == manifest['dependencies']['root_graph_sha256']
lockfile = repo/'Package.resolved'; lock = load(lockfile)
assert sha(lockfile.read_bytes()) == manifest['dependencies']['root_lock_sha256']
pins = {x['identity']:x for x in lock['pins']}; assert len(pins) == len(lock['pins']) == 27

def canonical(url):
    p = urlsplit(url)
    assert p.scheme == 'https' and p.hostname == 'github.com' and not p.username and not p.password
    return ('github.com'+p.path).lower().removesuffix('.git').strip('/')

nodes = {}; edges = defaultdict(set)
def visit(node):
    identity = node['identity']
    if identity in nodes:
        if identity != 'swift-mcp-sdk': assert canonical(node['url']) == canonical(nodes[identity]['url']) and node['version'] == nodes[identity]['version']
    else: nodes[identity] = node
    for child in node.get('dependencies',[]):
        edges[identity].add(child['identity']); visit(child)
visit(load(graphfile))
assert set(nodes) == set(pins)|{'swift-mcp-sdk'}
assert nodes['swift-mcp-sdk']['identity'] == 'swift-mcp-sdk'
base = repo/'.build/checkouts'
licenses = {}; components = []
for identity, pin in sorted(pins.items()):
    node = nodes[identity]; state = pin['state']; assert node['version'] == state['version']
    assert canonical(node['url']) == canonical(pin['location'])
    checkout = base/identity
    def git(*argv): return subprocess.check_output(['git','-C',str(checkout),*argv],text=True).strip()
    assert git('rev-parse','HEAD') == state['revision'] and not git('status','--porcelain')
    raw = subprocess.check_output(['git','-C',str(checkout),'ls-files','-z']).decode().split('\0')
    names = sorted(n for n in raw if n and re.match(r'(?i)^(license|licence|copying|notice)(\.|$|-)',Path(n).name) and (checkout/n).is_file())
    assert any('/' not in n and re.match(r'(?i)^(license|licence|copying)',n) for n in names)
    source = pin['location'].removesuffix('.git')
    files = []
    for name in names:
        data = (checkout/name).read_bytes()
        files.append({'path':name,'sha256':sha(data),'bytes':len(data),
            'source':source+'/blob/'+state['revision']+'/'+quote(name,safe='/')})
    licenses[identity] = files
    root_license = next(x for x in files if '/' not in x['path'] and re.match(r'(?i)^(license|licence|copying)',x['path']))
    component = {'type':'library','bom-ref':'swiftpm:'+identity+'@'+state['revision'], 'name':identity,'version':state['version'],
        'externalReferences':[{'type':'vcs','url':pin['location']}],
        'properties':[{'name':'swiftpm:revision','value':state['revision']},{'name':'swiftpm:root-license-path','value':root_license['path']},{'name':'swiftpm:root-license-sha256','value':root_license['sha256']}]}
    components.append(component)
refs = {c['name']:c['bom-ref'] for c in components};refs['swift-mcp-sdk'] = 'swift-mcp-sdk@07317eece78f15de8556014744905e3261329338'
bom = {'bomFormat':'CycloneDX','specVersion':'1.6','version':1,
    'metadata':{'timestamp':manifest['started'],'component':{'type':'library','name':'Swift-MCP-SDK','bom-ref':refs['swift-mcp-sdk'],
        'properties':[{'name':'swiftpm:source-commit','value':'07317eece78f15de8556014744905e3261329338'},{'name':'swiftpm:lock-sha256','value':sha(lockfile.read_bytes())}]}},
    'components':components,'dependencies':[{'ref':refs[name],'dependsOn':sorted(refs[x] for x in edges.get(name,set()))} for name in sorted(refs)]}

schemas = [load(args.schema_dir/n) for n in ('bom-1.6.schema.json','spdx.schema.json','jsf-0.82.schema.json')]
registry = Registry().with_resources((s['$id'],Resource.from_contents(s)) for s in schemas)
errors = sorted(jsonschema.Draft7Validator(schemas[0],registry=registry).iter_errors(bom),key=lambda e:list(map(str,e.path)))
if errors: raise SystemExit('CycloneDX schema validation failed: '+errors[0].message)

def version(text):
    assert re.fullmatch(r'\d+(?:\.\d+){0,2}',text)
    values = tuple(map(int,text.split('.'))); return values+(0,)*(3-len(values))
def affected(ver, expression):
    actual = version(ver)
    for clause in expression.split(','):
        match = re.fullmatch(r'\s*(<=|>=|<|>|=)\s*(\d+(?:\.\d+){0,2})\s*',clause)
        if not match: return None
        op, boundary = match.groups(); target = version(boundary)
        if not {'<':actual<target,'<=':actual<=target,'>':actual>target,'>=':actual>=target,'=':actual==target}[op]: return False
    return True

advisorybytes = args.advisories.read_bytes(); pages = json.loads(advisorybytes)
assert isinstance(pages,list) and all(isinstance(page,list) for page in pages)
feed = [entry for page in pages for entry in page]
assert all(entry.get('type') == 'reviewed' for entry in feed)
assert len(feed) < 100*len(pages) # Last page must be complete, not truncated.
lookup = {canonical(p['location']):p for p in pins.values()}; matches = []
for advisory in feed:
    for vulnerability in advisory.get('vulnerabilities',[]):
        if vulnerability['package']['ecosystem'] != 'swift': continue
        rawname = vulnerability['package']['name'].lower().removeprefix('https://').removeprefix('http://').removesuffix('.git').strip('/')
        pin = lookup.get(rawname)
        if pin is None: continue
        expression = vulnerability.get('vulnerable_version_range')
        try: result = affected(pin['state']['version'],expression)
        except (AssertionError,TypeError): result = None
        matches.append({'package':pin['identity'],'version':pin['state']['version'],'revision':pin['state']['revision'],
            'ghsa_id':advisory['ghsa_id'],'url':advisory['html_url'],'range':expression,
            'first_patched_version':vulnerability.get('first_patched_version'),'withdrawn_at':advisory.get('withdrawn_at'),
            'version_in_range':result})
retrieved = datetime.datetime.fromtimestamp(args.advisories.stat().st_mtime,datetime.timezone.utc).isoformat()
evidence = {'schema':'swift-mcp-rc1-dependency-evidence-v1','sdk_commit':manifest['sdk']['commit'],'sdk_tree':manifest['sdk']['tree'],
    'root_lock_sha256':sha(lockfile.read_bytes()),'recorded_graph_sha256':sha(graphfile.read_bytes()),'root_direct_packages':len(edges['swift-mcp-sdk']),
    'packages':len(pins),'graph_edges':sum(map(len,edges.values())),'tracked_license_notice_files':licenses,
    'advisory_source':'https://api.github.com/advisories?ecosystem=swift&type=reviewed&per_page=100',
    'advisory_file_mtime_utc':retrieved,'advisory_response_sha256':sha(advisorybytes),'advisories_in_feed':len(feed),
    'matched_ranges':matches,'scope':'SwiftPM root graph and reviewed Swift advisory records only; nested native components, other ecosystems, license compatibility and complete vulnerability coverage are not assessed.',
    'schema_validation':{'format':'CycloneDX 1.6','schema_sha256':sha((args.schema_dir/'bom-1.6.schema.json').read_bytes())}}
args.output_dir.mkdir(parents=True,exist_ok=True)
if args.unreviewed_advisories or args.repository_advisories:
    # Keep the original reviewed-URL inventory untouched; enriched data is
    # explicitly additive and identities without proof remain visible.
    inputs = [('global_reviewed',args.advisories,None)]
    if args.unreviewed_advisories:
        inputs.append(('global_unreviewed',args.unreviewed_advisories,None))
    inputs.extend(('repository',Path(path),identity) for identity,path in args.repository_advisories)
    enriched = {'schema':'swift-mcp-rc1-advisory-enrichment-v1','sources':[],'matches':[],
                'unresolved_identities':[],'ignored_ecosystems':{},
                'scope':'Only supplied global feeds and explicitly named repository feeds; no conclusion about unqueried repositories, vendors, ecosystems, native components or reachability.'}
    for kind,path,identity in inputs:
        raw=path.read_bytes(); source_pages=json.loads(raw)
        rows=[x for page in source_pages for x in page]
        if kind.startswith('global_'):
            expected=kind.removeprefix('global_')
            if any(row.get('type')!=expected for row in rows): raise SystemExit('unexpected advisory feed type')
        outcome=match_feed(list(pins.values()),source_pages,kind,identity)
        endpoint = ('https://api.github.com/advisories?ecosystem=swift&type='+kind.removeprefix('global_')+'&per_page=100') if kind.startswith('global_') else ('https://api.github.com/repos/'+canonical(pins[identity]['location']).removeprefix('github.com/')+'/security-advisories?per_page=100')
        enriched['sources'].append({'kind':kind,'repository_identity':identity,'declared_endpoint':endpoint,'sha256':sha(raw),
            'local_file_mtime_utc':datetime.datetime.fromtimestamp(path.stat().st_mtime,datetime.timezone.utc).isoformat(),
            'pages':[len(page) for page in source_pages],'records':len(rows)})
        enriched['matches'].extend(outcome['matches']);enriched['unresolved_identities'].extend(outcome['unresolved_identities'])
        for eco,count in outcome['ignored_ecosystems'].items(): enriched['ignored_ecosystems'][eco]=enriched['ignored_ecosystems'].get(eco,0)+count
    evidence['advisory_enrichment']=enriched
    evidence['schema']='swift-mcp-rc1-dependency-evidence-v2'
    evidence['scope']='Original reviewed Swift URL-only inventory plus separately identified supplied feeds; native components, unsupplied sources and reachability remain open.'
(args.output_dir/'RC1-DEPENDENCY-SBOM.cdx.json').write_text(json.dumps(bom,sort_keys=True,indent=2)+'\n')
(args.output_dir/'RC1-DEPENDENCY-EVIDENCE.json').write_text(json.dumps(evidence,sort_keys=True,indent=2)+'\n')
summary={'packages':len(pins),'root_direct_packages':len(edges['swift-mcp-sdk']),'edges':sum(map(len,edges.values())),
 'license_notice_files':sum(map(len,licenses.values())),'advisories_in_feed':len(feed),'matching_ranges':len(matches),
 'in_range':sum(x['version_in_range'] is True for x in matches),'unknown':sum(x['version_in_range'] is None for x in matches),
 'schema_validation':'PASS','advisory_response_sha256':sha(advisorybytes)}
if 'advisory_enrichment' in evidence:
    found=evidence['advisory_enrichment']
    summary['original_reviewed_url_only_in_range']=summary.pop('in_range')
    summary['enriched_in_range']=sum(x['version_in_range'] is True for x in found['matches'])
    summary['enriched_unknown_range']=sum(x['version_in_range'] is None for x in found['matches'])
    summary['unresolved_identities']=len(found['unresolved_identities'])
print(json.dumps(summary,sort_keys=True))
