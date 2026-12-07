#!/usr/bin/env python3
"""Check each generated protocol mapping without marking schema semantics reviewed."""
import argparse, hashlib, json, re
from pathlib import Path

def digest(data): return hashlib.sha256(data).hexdigest()
def main():
 p=argparse.ArgumentParser(); p.add_argument('--root',type=Path,required=True); p.add_argument('--matrix',type=Path,required=True); args=p.parse_args()
 src=args.root/'Sources/MCPProtocol/FrozenWireDefinitions.swift'; schema=args.root/'Sources/MCPProtocol/Resources/schema.json'
 source=src.read_text().splitlines(); data=schema.read_bytes(); document=json.loads(data); definitions=document['$defs']
 if digest(data)!='ef70b61f99b6d2e5e3b46863822eab08dff6a45bedc7a08914e0e5b133f40203': raise ValueError('frozen schema hash mismatch')
 cases={}; shapes={}; aliases={}; section=None
 for line_no,line in enumerate(source,1):
  if line=='public enum FrozenWireDefinition: String, Sendable, CaseIterable {': section='cases'; continue
  if line=='public enum WireShapes {': section='shapes'; continue
  if line=='public enum MCPWire {': section='aliases'; continue
  if line=='}': section=None; continue
  name=None
  if section=='cases':
   hit=re.fullmatch(r'    case ([A-Za-z][A-Za-z0-9]*)',line)
   if hit: name=hit.group(1); table=cases
  elif section=='shapes':
   hit=re.fullmatch(r'    public enum ([A-Za-z][A-Za-z0-9]*): WireShape \{ public static let definition = FrozenWireDefinition\.([A-Za-z][A-Za-z0-9]*) \}',line)
   if hit:
    if hit.group(1)!=hit.group(2): raise ValueError(f'shape mismatch at {line_no}')
    name=hit.group(1); table=shapes
  elif section=='aliases':
   hit=re.fullmatch(r'    public typealias ([A-Za-z][A-Za-z0-9]*) = WireProjection<WireShapes\.([A-Za-z][A-Za-z0-9]*)>',line)
   if hit:
    if hit.group(1)!=hit.group(2): raise ValueError(f'alias mismatch at {line_no}')
    name=hit.group(1); table=aliases
  if name:
   if name in table: raise ValueError(f'duplicate {name}')
   table[name]=line_no
 names=set(definitions)
 if len(names)!=155 or set(cases)!=names or set(shapes)!=names or set(aliases)!=names: raise ValueError('source/schema definition sets differ')
 matrix=json.loads(args.matrix.read_text()); symbols={tuple(s['path']):s for s in matrix['symbols'] if s['module']=='MCPProtocol'}; rows=[]
 for name in sorted(names):
  schema_digest=digest(json.dumps(definitions[name],sort_keys=True,ensure_ascii=False,separators=(',',':')).encode())
  for path,kind,ln in [(['FrozenWireDefinition',name],'swift.enum.case',cases[name]),(['WireShapes',name],'swift.enum',shapes[name]),(['WireShapes',name,'definition'],'swift.type.property',shapes[name]),(['MCPWire',name],'swift.typealias',aliases[name])]:
   s=symbols.get(tuple(path)); loc=(s or {}).get('location') or {}
   if not s or s['kind']!=kind or loc.get('uri')!='Sources/MCPProtocol/FrozenWireDefinitions.swift' or loc['position']['line']+1!=ln: raise ValueError(f'graph/source identity mismatch: {path}')
   if s['comment_present']: raise ValueError(f'unexpected direct documentation: {path}')
   rows.append({'module':'MCPProtocol','precise_identifier':s['precise_identifier'],'path':path,'kind':kind,'source_line':ln,'schema_definition':name,'canonical_definition_sha256':schema_digest,'documentation':'missing_direct_comment','review_status':('mapping_verified_semantic_review_pending' if s['semantic_review']=='unreviewed' else 'mapping_verified_'+s['semantic_review'])})
 print(json.dumps({'source_commit':'bc6c466071b39dcaac882942649c2581d29aacba','source_tree':'e7b829c11512b7090e9e4f0be3cb0b51e3f3949b','schema_sha256':digest(data),'source_sha256':digest(src.read_bytes()),'definition_count':len(names),'mapped_symbol_count':len(rows),'scope':'Structural source/graph/schema identity only. The contents and normative overlays of individual definitions still require semantic and independent review; individual semantic status is taken from the coverage matrix, not inferred from this mapping.','symbols':rows},indent=2))
if __name__=='__main__': main()
