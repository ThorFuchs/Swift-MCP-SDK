#!/usr/bin/env python3
"""Fail-closed reconciliation of frozen schema, mapped symbols and actual DocC render output."""
import argparse,hashlib,json,re
from pathlib import Path

def load(p): return json.loads(p.read_text(encoding='utf-8'))
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def flatten(nodes):
 out=[]
 for n in nodes:
  if n.get('type') in ('text','codeVoice'): out.append(n.get('text',n.get('code','')))
  elif 'inlineContent' in n: out.append(flatten(n['inlineContent']))
  elif 'content' in n and isinstance(n['content'],list): out.append(flatten(n['content']))
 return ''.join(out)
def normalized(s): return s.replace('’', "'").replace('‘', "'").replace('“', '"').replace('”', '"')
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for name in ('model','schema','mapping','graph','render-root'): p.add_argument('--'+name,required=True,type=Path)
 a=p.parse_args();model=load(a.model);schema=load(a.schema);mapping=load(a.mapping);graph=load(a.graph)
 if digest(a.schema)!=model['schema_sha256'] or digest(a.schema)!=mapping['schema_sha256']:raise ValueError('schema digest mismatch')
 names=set(schema['$defs']); pending=names-set(model['independently_reviewed_definitions'])
 if len(names)!=155 or names!=set(model['definitions']) or set(model.get('details',{}))!=pending or set(model.get('include_schema_fields_for',[]))!=pending or len(pending)!=139:raise ValueError('definition or review inventory mismatch')
 if graph['module']['name']!='MCPProtocol':raise ValueError('wrong graph module')
 ids={r['identifier']['precise']:r for r in graph['symbols']}
 if len(ids)!=764 or len(mapping['symbols'])!=620:raise ValueError('unexpected graph or mapping cardinality')
 by_name={n:[] for n in names}
 for r in mapping['symbols']:
  g=ids.get(r['precise_identifier']); n=r['schema_definition']
  if n not in by_name or not g or g['pathComponents']!=r['path'] or g['kind']['identifier']!=r['kind'] or g['accessLevel'] not in ('public','open'):raise ValueError('mapping mismatch')
  actual=hashlib.sha256(json.dumps(schema['$defs'][n],sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()).hexdigest()
  if actual!=r['canonical_definition_sha256']:raise ValueError('definition digest mismatch')
  by_name[n].append(r)
 if any(len(v)!=4 for v in by_name.values()) or len({r['precise_identifier'] for r in mapping['symbols']})!=620:raise ValueError('duplicate/incomplete mapping')
 rows=[]; links=0; notices=0
 for n in sorted(names):
  paths=[('definition',f'frozenwiredefinition/{n.lower()}.json'),('marker',f'wireshapes/{n.lower()}.json'),('property',f'wireshapes/{n.lower()}/definition.json'),('alias',f'mcpwire/{n.lower()}.json')]
  mapped={tuple(r['path']):r['precise_identifier'] for r in by_name[n]}
  expected=[('FrozenWireDefinition',n),('WireShapes',n),('WireShapes',n,'definition'),('MCPWire',n)]
  for i,((role,relative),key) in enumerate(zip(paths,expected)):
   f=a.render_root/relative;x=load(f)
   if x.get('metadata',{}).get('externalID')!=mapped[key] or not x.get('abstract'):raise ValueError('render identity/abstract mismatch '+n+' '+role)
   if i:
    refs=[r for r in x['abstract'] if r.get('type')=='reference' and r.get('isActive') and r.get('identifier','').endswith('/FrozenWireDefinition/'+n)]
    if len(refs)!=1:raise ValueError('unresolved canonical link '+n+' '+role)
    links+=1
   else:
    parts=[section for section in x.get('primaryContentSections',[]) if section.get('kind')=='content']
    content=[item for section in parts for item in section.get('content',[])]
    body=flatten(content); abstract=flatten(x['abstract'])
    if normalized(abstract)!=normalized(model['definitions'][n].replace('`','')):raise ValueError('abstract differs '+n)
    has_notice='This schema-derived description remains under semantic review.' in body
    if has_notice!=(n in pending):raise ValueError('review notice mismatch '+n)
    notices+=has_notice
    caveat=model.get('caveats',{}).get(n,'')
    caveat_text=re.sub(r'``[^`]+``', '', caveat).replace('`','')
    if caveat_text and normalized(caveat_text) not in normalized(body):raise ValueError('missing caveat '+n)
    if n in pending:
     if normalized(model['details'][n].replace('`','')) not in normalized(body):raise ValueError('missing curated detail '+n)
     paragraphs=[item for item in content if item.get('type')=='paragraph']; shape=schema['$defs'][n]
     for label,keys in [('Frozen schema required members: ',shape.get('required',[])),('Other declared members are optional in the frozen schema: ',sorted(set(shape.get('properties',{}))-set(shape.get('required',[]))))]:
      matches=[z for z in paragraphs if flatten(z.get('inlineContent',[])).startswith(label)]
      if bool(keys)!=(len(matches)==1):raise ValueError('schema field paragraph mismatch '+n+' '+label)
      if keys:
       actual=[z.get('code') for z in matches[0].get('inlineContent',[]) if z.get('type')=='codeVoice']
       if actual!=keys:raise ValueError('schema fields mismatch '+n+' '+label)
   rows.append({'definition':n,'role':role,'precise_identifier':mapped[key],'render_sha256':digest(f),'render_path':relative,'semantic_status':'CONTENT_REVISED_REVIEW_REQUIRED' if n in pending else 'PRIOR_REPRESENTATIVE_REVIEW_OWNER_ACCEPTANCE_PENDING'})
 if len(rows)!=620 or links!=465 or notices!=139:raise ValueError('unexpected render reconciliation counts')
 print(json.dumps({'status':'PASS_SCOPED_CONTENT_REVIEW_REQUIRED','schema_sha256':digest(a.schema),'model_sha256':digest(a.model),'graph_sha256':digest(a.graph),'definitions':len(names),'revised_definitions':len(pending),'rendered_entries':len(rows),'resolved_canonical_links':links,'review_notices':notices,'rows':rows},indent=2,ensure_ascii=False))
if __name__=='__main__':main()
