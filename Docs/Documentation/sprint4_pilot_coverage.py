import argparse,collections,hashlib,json,pathlib,sys
parser=argparse.ArgumentParser(); parser.add_argument('--graph',type=pathlib.Path,required=True); args=parser.parse_args()
root=pathlib.Path(__file__).resolve().parent
prior=json.loads((root/'closure-proposed-classifications.json').read_text()); graphpath=args.graph; graph=json.loads(graphpath.read_text())
graphs={s['identifier']['precise']:s for s in graph['symbols']}
ids={'s:11MCPProtocol10ScalarTextV11descriptionSSvp','s:11MCPProtocol10ScalarTextVyACSScfc','s:11MCPProtocol10ScalarTextV2eeoiySbAC_ACtFZ','s:11MCPProtocol10ScalarTextV4hash4intoys6HasherVz_tF','s:11MCPProtocol9RequestIDO','s:11MCPProtocol9RequestIDO_16maximumUTF8BytesAC4JSONAEO_SitKcfc','s:11MCPProtocol9RequestIDO5value4JSONAEOvp'}
updated=[];counts=collections.Counter(); found=set()
for row in prior['symbols']:
 new=row['proposed_classification']; marker=None
 if row['precise_identifier'] in ids:
  assert row['module']=='MCPProtocol'; s=graphs[row['precise_identifier']];assert s.get('docComment',{}).get('lines');found.add(row['precise_identifier']);new='documented'; marker='pilot proposed; independent agent review performed, owner acceptance pending'
 counts[new]+=1
 if row['module']=='MCPProtocol' and (row['precise_identifier'] in ids or row['precise_identifier'] in {'s:11MCPProtocol10ScalarTextV','s:11MCPProtocol9RequestIDO6stringyAcA10ScalarTextVcACmF','s:11MCPProtocol9RequestIDO7integeryAC4JSON10JSONNumberVcACmF','s:SQsRi_zRi0_zrlE2neoiySbx_xtFZ::SYNTHESIZED::s:11MCPProtocol10ScalarTextV'}):
  updated.append({'precise_identifier':row['precise_identifier'],'historical_classification':row['baseline_classification'],'pre_pilot_proposed':row['proposed_classification'],'pilot_proposed':new,'review_status':marker or 'unchanged; no new exception'})
assert found==ids
assert counts=={'documented':10,'partial':774,'missing':1766,'contradictory':9}
print(json.dumps({'status':'PROPOSED_REVIEW_REQUIRED','baseline_commit':'bc6c466071b39dcaac882942649c2581d29aacba','prior_overlay_sha256':hashlib.sha256((root/'closure-proposed-classifications.json').read_bytes()).hexdigest(),'pilot_symbol_graph_sha256':hashlib.sha256(graphpath.read_bytes()).hexdigest(),'combined_proposed_counts':dict(counts),'changed_count':len(found),'pilot_entries':updated},indent=2))
