#!/usr/bin/env python3
"""Reconcile reviewed Sprint 5 definitions and inherited-member render evidence.

This produces source-linked inventories for human review; it does not assign
semantic acceptance, waive exceptions, or infer safety from a passing check.
"""
import collections, hashlib, json, re
from pathlib import Path

ROOT=Path.cwd(); DOCS=ROOT/'Docs/Documentation'; TMP=Path('/private/tmp')
MODEL=DOCS/'SPRINT5-schema-model-draft-155.json'
SCHEMA=ROOT/'Sources/MCPProtocol/Resources/schema.json'
TS=ROOT/'Reference/Protocol/schema/2026-07-28/schema.ts'
DEPS=ROOT/'Sources/MCPProtocol/FrozenWireDependencies.swift'
OVERLAY=ROOT/'Sources/MCPProtocol/WireProjection.swift'
OLDGRAPHS=TMP/'swift-mcp-sprint2-work/inherited-symbolgraphs'
RENDER=TMP/'sprint6-framework-presentation'
OLDRENDER=DOCS/'inherited-render-audit.json'
MAPPING=DOCS/'generated-mapping-audit.json'
GRAPH=TMP/'sprint5-MCPProtocol-deprecation.symbols.json'

def sha(raw): return hashlib.sha256(raw).hexdigest()
def read(path): return json.loads(path.read_text())
def evidence(path): return {'path':str(path.relative_to(ROOT)), 'sha256':sha(path.read_bytes())}
model=read(MODEL); schema=read(SCHEMA)['$defs']; ts=TS.read_text(); dep=DEPS.read_text(); overlay=OVERLAY.read_text()
names=sorted(set(model['definitions'])-set(model['independently_reviewed_definitions']))
mapping=read(MAPPING)['symbols']; graph=read(GRAPH); graph_ids={r['identifier']['precise']:r for r in graph['symbols']}
assert graph['module']['name']=='MCPProtocol' and len(graph_ids)==764
assert len(names)==139 and sha(SCHEMA.read_bytes())==model['schema_sha256']
dep_matches=dict(re.findall(r'case \.(\w+): \[([^\]]*)\]',dep)); assert set(schema)==set(dep_matches)
rule_block=overlay.split('private struct NormativeRule:',1)[1].split('self.name = name',1)[0]
rules=set(re.findall(r'"([A-Za-z][A-Za-z0-9]+)"',rule_block))
expected_rules={'InputRequiredResult','CallToolResult','DiscoverResult','GetPromptResult','ListPromptsResult','ListResourcesResult','ListResourceTemplatesResult','ListToolsResult','ReadResourceResult','SubscriptionsListenResult','CompleteResult','Root','MetaObject','RequestMetaObject','ResultMetaObject','NotificationMetaObject','SubscriptionsListenResultMetaObject','ClientCapabilities','ServerCapabilities'}
assert rules==expected_rules
special={
 'CreateMessageRequestParams':'Frozen protocol: tools and toolChoice require a declared sampling.tools capability; the client may change or omit systemPrompt and ignore modelPreferences. The schema cannot compare against negotiated capabilities.',
 'ImageContent':'Schema describes base64 data and marks format byte; the annotation alone does not establish that the chosen validator validates base64.',
 'SubscriptionsAcknowledgedNotification':'The first acknowledgement is ordered per subscription; other subscriptions may interleave on stdio. The schema does not enforce ordering or correlate the requested filter.',
 'SubscriptionsAcknowledgedNotificationParams':'The protocol says notifications is the subset the server agreed to honor; its schema cannot compare it with a previous request.',
 'ProgressNotification':'The protocol restricts progress to active request tokens and requires increasing progress and cessation on completion. Shape validation is stateless and cannot prove those properties.',
 'ProgressNotificationParams':'The schema requires progress and progressToken; the protocol allows fractional progress/total and requires the progress value to increase across notifications.',
 'RequestMetaObject':'Protocol version and per-request capabilities are required; clientInfo is self-reported and is not an authentication or authorization identity.',
 'ResultMetaObject':'ServerInfo is self-reported and is not a verified identity or authorization decision.',
 'InputRequiredResult':'The SDK overlay requires input_required and at least one of inputRequests or requestState. The latter is opaque to clients and attacker-controlled on return; integrity protection can be required by the server.',
 'InputResponseRequestParams':'Returned requestState is attacker-controlled; a client echoes the exact value only for the corresponding original retry. The schema cannot enforce integrity, replay prevention, or association.',
 'CallToolRequestParams':'Tool name and request metadata are required; requestState and inputResponses are retry data and the schema does not enforce their cross-round association or security.',
 'GetPromptRequestParams':'Prompt name and request metadata are required; requestState and inputResponses are retry data and the schema does not enforce their cross-round association or security.',
 'ReadResourceRequestParams':'Resource URI and request metadata are required; requestState and inputResponses are retry data and the schema does not enforce their cross-round association or security.',
 'CacheableResult':'The frozen schema requires nonnegative integer ttlMs and public/private cacheScope; private scope prohibits cross-authorization-context sharing. The TypeScript number type differs.',
 'PrimitiveSchemaDefinition':'The schema description says no arrays while its anyOf includes multi-select array definitions; owner authority decision remains open.',
 'JSONValue':'Frozen JSON Schema omits null and noninteger number values allowed by the TypeScript expression; owner authority decision remains open.',
 'ClientNotification':'The frozen cancellation description and stdio special case must not be used to claim arbitrary server-initiated cancellation or a tested HTTP lifecycle.',
 'TaskOwner':'Not a frozen schema definition.'}
paths={
 'Reference/Protocol/docs/specification/2026-07-28/basic/index.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/basic/patterns/mrtr.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/basic/patterns/subscriptions.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/basic/patterns/progress.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/basic/patterns/cancellation.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/utilities/caching.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/client/sampling.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/resources.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/tools.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/prompts.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/client/elicitation.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/utilities/completion.mdx',
 'Reference/Protocol/docs/specification/2026-07-28/server/utilities/pagination.mdx'}
refs={p:sha((ROOT/p).read_bytes()) for p in sorted(paths)}
rows=[]
for n in names:
 mapped=[r for r in mapping if r['schema_definition']==n]; assert len(mapped)==4 and len({r['precise_identifier'] for r in mapped})==4
 for r in mapped:
  g=graph_ids[r['precise_identifier']]; assert g['accessLevel'] in ('public','open') and g['kind']['identifier']==r['kind'] and g['pathComponents']==r['path']
 d=schema[n]; defs=set(re.findall(r'"([A-Za-z][A-Za-z0-9]+)"',dep_matches[n])); m=list(re.finditer(r'\b(?:interface|type|enum)\s+'+re.escape(n)+r'\b',ts)); assert len(m)==1
 row={'definition':n,'schema_pointer':'#/$defs/'+n,'schema_definition_sha256':sha(json.dumps(d,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode()),
      'mapped_public_symbol_identifiers':[r['precise_identifier'] for r in mapped], 'typescript_declaration_line':ts.count('\n',0,m[0].start())+1,'required_fields':d.get('required',[]),
      'declared_fields':sorted(d.get('properties',{})), 'root_reference':d.get('$ref'),
      'reachable_sdk_overlay_definitions':sorted(defs & rules),
      'canonical_summary':model['definitions'][n], 'existing_caveat':model.get('caveats',{}).get(n),
      'prior_independent_review_level':model['review_levels'][n],
      'current_review':'SCOPED_DESCRIPTION_AND_SCHEMA_REVIEW_COMPLETE_OWNER_ACCEPTANCE_PENDING',
      'quality_classification':'partial_pending_owner_review',
      'review_observation':special.get(n,'Compared the canonical summary with the frozen schema shape and the retained prior schema/TypeScript review; schema validation alone is not evidence of cross-message, transport, identity or release behavior.')}
 rows.append(row)
assert len(rows)==len({r['definition'] for r in rows})==139
packet={'status':'REVIEW_COMPLETE_WITH_FOLLOWUPS_NOT_ADMITTED','scope':'139 canonical descriptions at the Sprint 5 checkpoint. Description-level static review including prior independent work, selected normative text and overlay/shape checks; not an exhaustive audit of every field, implementation path or protocol paragraph.','source_baseline':'bc6c466071b39dcaac882942649c2581d29aacba','documentation_parent':'c11f159e35b22889ed8669fc87068cef854690ae','model':evidence(MODEL),'schema':evidence(SCHEMA),'typescript':evidence(TS),'projection':evidence(OVERLAY),'dependencies':evidence(DEPS),'mapping':evidence(MAPPING),'graph_sha256':sha(GRAPH.read_bytes()),'selected_protocol_reference_hashes':refs,'entries':rows}
(TMP/'SPRINT6-canonical-review.json').write_text(json.dumps(packet,indent=2,ensure_ascii=False)+'\n')

historical=read(DOCS/'closure-exact-reconciliation.json'); framework=[r for r in historical['entries'] if r['origin']=='framework_synthesized_graph_origin']; assert len(framework)==284
protocol_extra=[r for r in read(DOCS/'SPRINT5-framework-review.json')['entries'] if r['historical_origin_class']=='location_absent_compiler_synthesis_candidate']; assert len(protocol_extra)==4
old={r['precise_identifier']:r for r in read(OLDRENDER)['symbols']}; assert len(old)==137
new={}
for p in RENDER.glob('output*/MCP*/*.doccarchive/data/documentation/**/*.json'):
 x=read(p); identifier=x.get('metadata',{}).get('externalID')
 if identifier: new.setdefault(identifier,[]).append((p,x))
graphs={}; relations={}; symbols={}
for mod in {r['module'] for r in framework}:
 p=OLDGRAPHS/(mod+'.symbols.json'); graphs[mod]=read(p); symbols[mod]={x['identifier']['precise']:x for x in graphs[mod]['symbols']}
 relations[mod]={x['source']:x for x in graphs[mod]['relationships'] if x['kind']=='memberOf' and 'sourceOrigin' in x}
rows=[]
for r in framework:
 mod=r['module']; ident=r['precise_identifier']; rel=relations[mod][ident]; owner=symbols[mod].get(rel['target'],{}); source=owner.get('location',{}); uri=source.get('uri',''); suffix=uri.split('/Sources/',1)[-1] if '/Sources/' in uri else None
 if ident in old:
  x=old[ident]; presentation=x['render_status']; render_hash=x['render_sha256']; render_provenance='Sprint 2 four-module static proof archive'
 else:
  matches=new.get(ident,[]); assert len(matches)==1,(mod,r['path'],len(matches)); p,x=matches[0]; a=''.join(v.get('text',v.get('code','')) for v in x.get('abstract',[])); presentation='inherited_placeholder' if a.startswith('Inherited from ') else 'abstract_present' if a else 'no_abstract'; render_hash=sha(p.read_bytes()); render_provenance='Sprint 6 isolated module-only presentation archive'
 assert presentation=='inherited_placeholder'
 origin=rel['sourceOrigin']['displayName']; owner_name='.'.join(r['path'][:-1]); category='conditional_owner_documentation_review'; note='The rendered member is a framework inherited placeholder; the owner type remains responsible for SDK-specific semantics.'
 if origin.startswith('Actor.'):
  category='conditional_actor_contract_review'; note='Swift actor-isolation/executor method; preserve the exact overload and availability. Owner documentation must cover SDK-specific isolation, lifetime and cancellation; an inherited placeholder does not establish those contracts.'
 elif origin.startswith('Error.'):
  category='conditional_error_presentation_review'; note='Foundation Error localizedDescription; do not promise a stable protocol code, localized text or transport error from the inherited placeholder. Verify any owner-specific LocalizedError/bridging behavior.'
 elif origin.startswith('RawRepresentable.hash'):
  note='Swift RawRepresentable hash contribution uses rawValue on this pinned toolchain; type-specific raw values and equality must remain documented. Do not promise stable hash values.'
 elif origin.startswith('RawRepresentable.encode') or origin.startswith('RawRepresentable.init(from'):
  category='conditional_codable_wire_format_review'; note='RawRepresentable Codable behavior is framework-provided; the SDK TaskStatus raw values, including input_required, and unknown-value behavior need type-level documentation and owner review.'
 elif origin.startswith('Comparable.'):
  category='conditional_custom_order_review'; note='Framework comparison/range operation depends on MCPClient.LoggingLevel’s SDK-defined < ordering: debug through emergency. Owner must review the ordering and range preconditions.'
 elif origin.startswith('Equatable.'):
  note='Inherited inequality derives from equality; SDK-specific equality of the owning type and its members must be assessed separately.'
 if mod=='MCPProtocol' and owner_name=='ScalarText': note='Inherited inequality negates ScalarText equality; the SDK equality explicitly compares exact UTF-8 bytes and the owner type documents that distinction.'
 if mod=='MCPServer' and owner_name=='VerifiedPrincipal': note='Inherited inequality derives from synthesized equality over ScalarText issuer, subject, resource and the scopes set; this is not by itself an authorization decision.'
 if mod=='MCPTasks' and owner_name in {'TaskOwner','TaskRecord'}:
  category='HOLD_OWNER_IDENTITY_REVIEW'; note='TaskOwner stores String issuer/subject/resource and synthesized equality; InMemoryTaskStore uses owner equality. Swift String can compare canonically equivalent spellings equal while ScalarText equality uses exact UTF-8. TaskRecord equality also includes its TaskOwner. An actual SDK probe with two hand-constructed principals reproduced unequal principals, equal TaskOwner values and a successful in-memory load under the second owner. The owner must assess accepted identity inputs and end-to-end authorization; no network exploit is asserted.'
 rows.append({'module':mod,'precise_identifier':ident,'path':r['path'],'historical_classification':r['classification'],'source_origin':rel['sourceOrigin'],'owner_source_path':('Sources/'+suffix) if suffix else None,'owner_source_line':source.get('position',{}).get('line',-1)+1 if source else None,'availability':r.get('availability',[]),'presentation':presentation,'render_sha256':render_hash,'render_provenance':render_provenance,'review_status':'FRAMEWORK_BEHAVIOR_REVIEWED_EXCEPTION_NOT_ADMITTED','proposed_disposition':category,'sdk_specific_considerations':note})
assert len(rows)==len({(r['module'],r['precise_identifier']) for r in rows})==284
for r in protocol_extra:
 r['review_status']='FRAMEWORK_REQUIREMENT_REVIEWED_EXCEPTION_NOT_ADMITTED';r['proposed_disposition']='conditional_raw_value_initializer_review';r['sdk_specific_considerations']='The compiler-synthesized failable RawRepresentable initializer maps the declared case raw values and fails for an unmatched value. Exact matching behavior follows the raw type; the owner enum must document its values. No exception is approved.'
rows.sort(key=lambda r:(r['module'],r['precise_identifier']))
(TMP/'SPRINT6-framework-review.json').write_text(json.dumps({'status':'REVIEWED_EXCEPTIONS_NOT_ADMITTED','source_commit':historical['source_commit'],'source_tree':historical['source_tree'],'framework_graph_entries':284,'additional_MCPProtocol_location_absent_synthesis_candidates':4,'presentation_counts':dict(collections.Counter(r['presentation'] for r in rows)),'recommendation_counts':dict(collections.Counter(r['proposed_disposition'] for r in rows)),'entries':rows,'additional_candidates':protocol_extra},indent=2,ensure_ascii=False)+'\n')
print('canonical entries',len(packet['entries']),'framework entries',len(rows),'presentation',collections.Counter(r['presentation'] for r in rows),'recommendations',collections.Counter(r['proposed_disposition'] for r in rows))
