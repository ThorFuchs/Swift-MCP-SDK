import json, hashlib, collections
from pathlib import Path
x=json.load(open('Docs/Documentation/coverage.json'))['symbols']; eligible=[s for s in x if s['classification'] in ('partial','missing')]; selected={}
def rank(s):return hashlib.sha256((s['module']+'\0'+s['precise_identifier']).encode()).hexdigest()
for label,fn in [('module_class',lambda s:(s['module'],s['classification'])),('kind_class',lambda s:(s['kind'],s['classification']))]:
 groups=collections.defaultdict(list)
 for s in eligible: groups[fn(s)].append(s)
 for group,items in sorted(groups.items()):
  s=min(items,key=rank); key=(s['module'],s['precise_identifier']); selected.setdefault(key,{'symbol':s,'buckets':[]})['buckets'].append(label+':'+','.join(group))
for m,path in [('MCPStdio',['StdioTransport','run(server:principal:origin:)']),('MCPHTTP',['HTTPTransport','shutdown()']),('MCPTasks',['TaskRuntime','run()']),('MCPServer',['Server','dispatch(_:principal:origin:mirror:send:)']),('MCPClientAuthorization',['OAuthClient','handleChallenge(_:)']),('MCPServer',['RequestBudget','reserve(_:library:)']),('MCPInProcess',['InProcessSession','close()']),('MCPTasksSQLite',['SQLiteTaskStore','open(_:maximumPayloadBytes:)']),('MCPServer',['RequestContext','checkCancellation()'])]:
 match=[s for s in x if s['module']==m and s['path']==path];
 if len(match)!=1: print('HIGH RISK SELECTOR MISSING',m,path);continue
 s=match[0];key=(s['module'],s['precise_identifier']);selected.setdefault(key,{'symbol':s,'buckets':[]})['buckets'].append('high_risk')
for s in x:
 if s['classification'] in ('contradictory','documented'):
  key=(s['module'],s['precise_identifier']);selected.setdefault(key,{'symbol':s,'buckets':[]})['buckets'].append('all_'+s['classification'])
for name,group in [('synth_documented',[s for s in x if '::SYNTHESIZED::' in s['precise_identifier'] and s['classification']=='documented']),('synth_partial',[s for s in x if '::SYNTHESIZED::' in s['precise_identifier'] and s['classification']=='partial']),('synth_missing',[s for s in x if '::SYNTHESIZED::' in s['precise_identifier'] and s['classification']=='missing'])]:
 if group:
  s=min(group,key=rank);key=(s['module'],s['precise_identifier']);selected.setdefault(key,{'symbol':s,'buckets':[]})['buckets'].append(name)
rows=[]
for key,item in sorted(selected.items()):
 s=item['symbol']; loc=s.get('location') or {}; rows.append({'module':s['module'],'id':s['precise_identifier'],'path':s['path'],'kind':s['kind'],'classification':s['classification'],'buckets':item['buckets'],'location':loc,'reason':s.get('classification_reasons'),'documentation':s.get('documentation')})
Path('/private/tmp/independent-sprint2-sample.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False)+'\n')
print('sample',len(rows))
for r in rows: print(r['module'],'.'.join(r['path']),r['classification'],','.join(r['buckets']),r['location'].get('uri'),r['location'].get('position',{}).get('line'))
