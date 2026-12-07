#!/usr/bin/env python3
"""Inventory rendered abstracts for graph-origin SDK members in a DocC archive."""
import argparse,collections,hashlib,json
from pathlib import Path

def main():
 p=argparse.ArgumentParser(); p.add_argument('--archive',type=Path,required=True); p.add_argument('--matrix',type=Path,required=True); a=p.parse_args()
 modules={'MCPProtocol','MCPServer','MCPClient','MCPStdio'}; matrix=json.loads(a.matrix.read_text()); members=[s for s in matrix['symbols'] if s['module'] in modules and s['semantic_review'].startswith('graph_origin_reviewed')]; index=collections.defaultdict(list); base=a.archive/'data/documentation'
 if not base.is_dir(): raise ValueError('archive data/documentation missing')
 for path in base.rglob('*.json'):
  raw=path.read_bytes(); obj=json.loads(raw); key=obj.get('metadata',{}).get('externalID')
  if key: index[key].append((path,obj,hashlib.sha256(raw).hexdigest()))
 rows=[]
 for s in members:
  matches=index.get(s['precise_identifier'],[])
  if len(matches)!=1: raise ValueError('expected one rendered symbol: '+s['precise_identifier'])
  path,obj,digest=matches[0]; abstract=''.join(v.get('text',v.get('code','')) for v in obj.get('abstract',[]))
  disposition='inherited_placeholder' if abstract.startswith('Inherited from ') else ('abstract_present' if abstract else 'no_abstract')
  rows.append({'module':s['module'],'precise_identifier':s['precise_identifier'],'path':s['path'],'render_path':str(path.relative_to(a.archive)),'render_sha256':digest,'abstract':abstract,'render_status':disposition,'classification':s['classification']})
 print(json.dumps({'source_commit':matrix['source_commit'],'source_tree':matrix['source_tree'],'scope':'Existing static proof archive for four modules only; no new DocC build or claim about other products.','modules':sorted(modules),'count':len(rows),'counts':dict(collections.Counter(r['render_status'] for r in rows)),'symbols':sorted(rows,key=lambda r:(r['module'],r['precise_identifier']))},indent=2,ensure_ascii=False))
if __name__=='__main__':
 try: main()
 except (ValueError,KeyError,OSError,json.JSONDecodeError) as e: raise SystemExit('Render audit failed closed: '+str(e))
