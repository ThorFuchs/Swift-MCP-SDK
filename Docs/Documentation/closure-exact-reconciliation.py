#!/usr/bin/env python3
"""Fail-closed reconciliation of graph entries with the baseline coverage and ledger."""
import argparse,collections,hashlib,json
from pathlib import Path

def main():
 p=argparse.ArgumentParser(); p.add_argument('--graphs',type=Path,required=True); p.add_argument('--inherited-graphs',type=Path,required=True); p.add_argument('--docs',type=Path,required=True); args=p.parse_args()
 read=lambda p: json.loads(p.read_bytes())
 matrix=read(args.docs/'coverage.json'); ledger=read(args.docs/'semantic-reviews.json'); inv=read(args.docs/'inventory.json'); products=set(inv['products']); rows={}; all_occ=collections.Counter(); files=[]; ignored=collections.Counter(); expected_direct={x['file']:x['sha256'] for x in matrix['inputs']}; expected_inherited={x['file']:x['sha256'] for x in matrix['inherited_inputs']}
 if matrix['source_commit']!=ledger['source_commit'] or matrix['source_tree']!=ledger['source_tree']: raise ValueError('baseline identity mismatch')
 for path in sorted(args.graphs.glob('*.symbols.json')):
  raw=path.read_bytes(); g=json.loads(raw); module=g['module']['name']; expected=path.name.split('@',1)[0].removesuffix('.symbols.json')
  if module!=expected: raise ValueError('module/file mismatch '+str(path))
  digest=hashlib.sha256(raw).hexdigest()
  if expected_direct.get(path.name)!=digest: raise ValueError('direct graph hash mismatch '+path.name)
  files.append({'file':path.name,'module':module,'sha256':digest,'platform':g['module'].get('platform')})
  for s in g['symbols']:
   key=(module,s['identifier']['precise']); access=s['accessLevel']; all_occ[key]+=1
   if module not in products or access not in ('public','open') or s.get('spi') or s.get('isSPI'):
    ignored[(module,access,'spi' if s.get('spi') or s.get('isSPI') else 'other')]+=1; continue
   if key in rows: raise ValueError('duplicate included graph identity '+repr(key))
   rows[key]=s
 if set(expected_direct)!=set(f['file'] for f in files): raise ValueError('direct graph files differ')
 if len(products)!=20 or products-set(f['module'] for f in files): raise ValueError('public product graphs missing')
 matrix_index={}
 for s in matrix['symbols']:
  key=(s['module'],s['precise_identifier'])
  if key in matrix_index: raise ValueError('duplicate matrix identity '+repr(key))
  matrix_index[key]=s
 ledger_index={}
 for r in ledger['reviews']:
  key=(r['module'],r['precise_identifier'])
  if key in ledger_index: raise ValueError('duplicate review identity '+repr(key))
  ledger_index[key]=r
 if set(rows)!=set(matrix_index) or set(rows)!=set(ledger_index): raise ValueError('graph/matrix/ledger exact sets differ')
 inherited={}
 for path in sorted(args.inherited_graphs.glob('*.symbols.json')):
  raw=path.read_bytes(); g=json.loads(raw); module=g['module']['name']
  if expected_inherited.get(path.name)!=hashlib.sha256(raw).hexdigest(): raise ValueError('inherited graph hash mismatch '+path.name)
  for s in g['symbols']:
   if module not in products or s['accessLevel'] not in ('public','open') or s.get('spi') or s.get('isSPI'): continue
   key=(module,s['identifier']['precise'])
   if key in inherited: raise ValueError('duplicate inherited identity '+repr(key))
   inherited[key]=s
 if set(expected_inherited)!=set(p.name for p in args.inherited_graphs.glob('*.symbols.json')): raise ValueError('inherited graph files differ')
 if set(inherited)!=set(rows): raise ValueError('direct/inherited graph identity sets differ')
 render=read(args.docs/'inherited-render-audit.json'); presentation={(r['module'],r['precise_identifier']):r['render_status'] for r in render['symbols']}
 mapping=read(args.docs/'generated-mapping-audit.json'); generated={(r['module'],r['precise_identifier']) for r in mapping['symbols']}
 relationships=matrix['relationships']; defaults={(r['module'],r['source']) for r in relationships if r['kind']=='defaultImplementationOf'}
 origins=collections.defaultdict(list)
 for rel in relationships:
  if rel['kind']=='memberOf' and '::SYNTHESIZED::' in rel['source']: origins[(rel['module'],rel['source'])].append(rel)
 byprecise=collections.defaultdict(list); out=[]
 for key,g in sorted(rows.items()):
  s=matrix_index[key]; r=ledger_index[key]; module,precise=key; byprecise[precise].append(module)
  if s['kind']!=g['kind']['identifier'] or s['access_level']!=g['accessLevel'] or s['classification']!=r['classification']: raise ValueError('kind/access/classification mismatch '+repr(key))
  if s['path']!=g['pathComponents'] or s.get('availability',[])!=g.get('availability',[]): raise ValueError('path/availability mismatch '+repr(key))
  if not r.get('evidence') or not r.get('reason') or s['semantic_review']=='unreviewed': raise ValueError('unreviewed/missing evidence '+repr(key))
  synth='::SYNTHESIZED::' in precise; review_type=r.get('review_type','source'); loc=s.get('location') or {}
  if synth:
   parts=precise.split('::SYNTHESIZED::'); links=origins.get(key,[])
   if len(parts)!=2 or len(links)!=1 or links[0].get('target')!=parts[1] or links[0].get('sourceOrigin',{}).get('identifier')!=parts[0]: raise ValueError('invalid synthesized origin '+repr(key))
  if synth and review_type=='graph_origin': origin='framework_synthesized_graph_origin'
  elif synth: origin='sdk_extension_synthesized_instance'
  elif not loc: origin='location_absent_compiler_synthesis_candidate'
  elif loc.get('uri_kind')=='source-relative': origin='sdk_source_located'
  else: origin='other_or_unresolved'
  out.append({'module':module,'precise_identifier':precise,'kind':s['kind'],'access_level':s['access_level'],'path':s['path'],'origin':origin,'generated_frozen_mapping':key in generated,'default_implementation_relationship':key in defaults,'documentation_provenance':s.get('documentation_provenance'),'classification':s['classification'],'availability':s.get('availability',[]),'presentation':presentation.get(key,'not_assessed' if origin=='framework_synthesized_graph_origin' else 'not_evaluated')})
 duplicates={k:v for k,v in byprecise.items() if len(v)>1}
 counts=lambda f: dict(sorted(collections.Counter(f(r) for r in out).items()))
 report={'source_commit':matrix['source_commit'],'source_tree':matrix['source_tree'],'graph_entries':len(rows),'unique_precise_identifiers':len(byprecise),'review_records':len(ledger_index),'graph_matrix_ledger_exact_match':True,'direct_inherited_exact_match':True,'cross_module_exact_identifier_duplicates':duplicates,'duplicate_graph_occurrences':[{'module':k[0],'precise_identifier':k[1],'occurrences':n} for k,n in sorted(all_occ.items()) if n>1], 'origin_counts':counts(lambda r:r['origin']),'presentation_counts':counts(lambda r:r['presentation']),'classifications':counts(lambda r:r['classification']),'kind_counts':counts(lambda r:r['kind']),'access_counts':counts(lambda r:r['access_level']),'availability_entries':sum(bool(r['availability']) for r in out),'generated_frozen_mappings':sum(r['generated_frozen_mapping'] for r in out),'default_implementation_entries':sum(r['default_implementation_relationship'] for r in out),'ignored_by_module':[{'module':k[0],'access':k[1],'class':k[2],'count':v} for k,v in sorted(ignored.items())], 'inputs':files,'limitations':['Graph entries are not a count of unique SDK-authored declarations; location-absent entries are not presumed framework-owned.','Different synthesized contextual identifiers can share an origin without being exact duplicates.','Availability is what one arm64 macOS graph emitted; omitted APIs on other targets cannot be inferred.','An inherited placeholder is a presentation observation, not a documentation exception or independent semantic acceptance.'],'entries':out}
 print(json.dumps(report,indent=2,ensure_ascii=False))
if __name__=='__main__':
 try: main()
 except (ValueError,KeyError,OSError,json.JSONDecodeError) as e: raise SystemExit('Reconciliation failed closed: '+str(e))
