#!/usr/bin/env python3
"""Build a reviewed, project-hosted Swift MCP SDK documentation preview."""
import argparse
import hashlib
import html
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import shutil
import subprocess
import urllib.parse

BASE='/Swift-MCP-SDK'
URL='https://thorfuchs.github.io'+BASE+'/'
REPOSITORY='https://github.com/ThorFuchs/Swift-MCP-SDK'
SDK_SOURCE='bc6c466071b39dcaac882942649c2581d29aacba'
DOC_SOURCE='3c8c4ed30a0b95aa54901338665d2066f414a6a4'
DOC_TREE=REPOSITORY+'/tree/'+DOC_SOURCE+'/MCPProtocol.docc'
DOC_BLOB=REPOSITORY+'/blob/'+DOC_SOURCE+'/MCPProtocol.docc'
ICON='data:image/svg+xml,%3Csvg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 64 64%22%3E%3Cpath fill=%22%23e77845%22 d=%22M32 4 60 32 32 60 4 32z%22/%3E%3C/svg%3E'
GROUPS={
 'Core SDK': [('MCPProtocol','Wire models, exact request identities and frozen-schema projections.'),('MCPServer','Server dispatch, tools, resources and prompts.'),('MCPClient','Client requests, responses and subscriptions.'),('MCPInProcess','Direct client–server integration within a process.')],
 'Transports and Authorization': [('MCPStdio','Server transport for standard input and output.'),('MCPClientStdio','Client transport for a local subprocess.'),('MCPHTTP','HTTP server transport.'),('MCPHTTPClient','HTTP client transport.'),('MCPHTTPAuthorization','HTTP protected-resource authorization integration.'),('MCPClientAuthorization','Client-side authorization integration.')],
 'Extensions': [('MCPTasks','Task-oriented server functionality.'),('MCPTasksClient','Client support for task-oriented operations.'),('MCPTasksSQLite','SQLite-backed task storage.'),('MCPSkills','Server-side Skills integration.'),('MCPSkillsClient','Client-side Skills integration.'),('MCPApps','Server-side MCP Apps integration.')],
 'Lifecycle, Observability and Testing': [('MCPServiceLifecycle','Service and transport lifecycle coordination.'),('MCPObservability','Diagnostics and instrumentation integration.'),('MCPServerTesting','Server testing utilities.'),('MCPTasksTesting','Task storage testing utilities.')],
}
PRODUCTS={name for group in GROUPS.values() for name,_ in group}
assert len(PRODUCTS)==20

STYLE='''
:root { color-scheme:light dark; --bg:#f7f9fc; --surface:#fff; --text:#182335; --muted:#4e5d73; --blue:#135dc7; --border:#dce3ed; --accent:#e77845; }
* { box-sizing:border-box } body { margin:0; background:var(--bg); color:var(--text); font:17px/1.65 system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif }
a { color:var(--blue); text-underline-offset:.18em } a:hover { text-decoration-thickness:2px } a:focus-visible { outline:3px solid var(--blue); outline-offset:4px; border-radius:2px }
.skip { position:absolute; top:-100px; left:1rem; padding:.6rem 1rem; background:var(--surface); z-index:2 } .skip:focus { top:1rem }
.wrap { max-width:1160px; margin:auto; padding:0 28px } header { border-bottom:1px solid var(--border); background:var(--surface) } .top { min-height:76px; display:flex; align-items:center; justify-content:space-between; gap:1rem } .brand { color:var(--text); font-weight:750; text-decoration:none; letter-spacing:-.03em } .mark { color:var(--accent); margin-right:.45rem } nav { display:flex; flex-wrap:wrap; gap:1.2rem; font-size:.9rem }
.hero { padding:72px 0 52px; max-width:870px } .badge { display:inline-block; padding:.23rem .65rem; border:1px solid var(--border); border-radius:99px; font-size:.76rem; font-weight:700; letter-spacing:.04em; text-transform:uppercase; color:var(--muted); background:var(--surface) } h1 { margin:.75rem 0 1rem; font-size:clamp(2.45rem,6vw,4.4rem); line-height:1.08; letter-spacing:-.055em } .lead { color:var(--muted); font-size:1.15rem; max-width:760px } .actions { display:flex; gap:1rem; flex-wrap:wrap; margin-top:1.8rem; align-items:center } .button { display:inline-block; padding:.68rem 1rem; border-radius:9px; background:var(--blue); color:white; text-decoration:none; font-weight:650 }
section { padding:2.2rem 0; border-top:1px solid var(--border) } h2 { font-size:1.7rem; letter-spacing:-.035em; margin:0 0 .4rem } h3 { margin:0 0 .5rem; font-size:1.05rem } .muted { color:var(--muted) } .intro { max-width:820px } .columns { display:grid; grid-template-columns:repeat(3,minmax(0,1fr)); gap:1rem; margin-top:1.3rem } .card { background:var(--surface); border:1px solid var(--border); border-radius:14px; padding:1.15rem 1.2rem; min-width:0 } .card p { margin:.3rem 0; color:var(--muted); font-size:.94rem } .products { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:1rem; margin:1.2rem 0 2.4rem } .product h4 { margin:0 0 .4rem; overflow-wrap:anywhere; font-size:1rem } .status { display:inline-block; margin-top:.6rem; color:var(--muted); font-size:.78rem; font-weight:600 } .section-head { margin:1.5rem 0 .25rem } footer { border-top:1px solid var(--border); padding:2rem 0 3rem; color:var(--muted); font-size:.86rem } code { overflow-wrap:anywhere } .notice { border-left:3px solid var(--accent); padding:.3rem 1rem; background:var(--surface); margin:1.4rem 0 }
@media (max-width:900px) { .products { grid-template-columns:repeat(2,minmax(0,1fr)) } .columns { grid-template-columns:1fr } } @media (max-width:560px) { .wrap { padding:0 18px } .top { align-items:flex-start; flex-direction:column; padding:1rem 0 } .hero { padding:48px 0 38px } .products { grid-template-columns:1fr } nav { gap:.8rem } }
@media (prefers-color-scheme:dark) { :root { --bg:#101722; --surface:#182231; --text:#eaf0f9; --muted:#b3c1d3; --blue:#8ebeff; --border:#304156; --accent:#ffab7b } .button { color:#101722 } }
'''

class Links(HTMLParser):
 def __init__(self): super().__init__();self.urls=[]
 def handle_starttag(self,tag,attrs):
  for k,v in attrs:
   if k in ('href','src') and v:self.urls.append(v)

def git(*args):
 return subprocess.check_output(['git',*args],cwd=Path(__file__).resolve().parent,text=True).strip()
def sha(data): return hashlib.sha256(data).hexdigest()
def landing(commit,modules):
 groups=[]
 for heading,products in GROUPS.items():
  cards=[]
  for name,description in products:
   if name in modules:
    ref=f'<a class="status" href="{BASE}/{name}/documentation/{name.lower()}/">API reference →</a>'
   else: ref='<span class="status">Reference in preparation</span>'
   cards.append(f'<article class="card product"><h4>{name}</h4><p>{description}</p>{ref}</article>')
  groups.append(f'<h3 class="section-head">{heading}</h3><div class="products">'+''.join(cards)+'</div>')
 guide=(f'<a href="{BASE}/MCPProtocol/documentation/mcpprotocol/understandingwiremodel/">Understand the wire model →</a>' if 'MCPProtocol' in modules else f'<a href="{DOC_BLOB}/UnderstandingWireModel.md">Read the source guide on GitHub →</a>')
 return f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="description" content="Development preview of the Swift MCP SDK documentation."><link rel="icon" href="{ICON}"><link rel="canonical" href="{URL}"><title>Swift MCP SDK — Developer Documentation</title><style>{STYLE}</style></head>
<body><a class="skip" href="#main">Skip to content</a><header><div class="wrap top"><a class="brand" href="{BASE}/"><span class="mark">◆</span> Swift MCP SDK</a><nav aria-label="Primary"><a href="#start">Get started</a><a href="#architecture">Architecture</a><a href="#guides">Guides</a><a href="#source-docs">Source docs</a><a href="#products">Products</a><a href="{REPOSITORY}">GitHub ↗</a></nav></div></header>
<main id="main" class="wrap"><div class="hero"><span class="badge">Development preview</span><h1>Build with the<br>Model Context Protocol.</h1><p class="lead">A modular Swift SDK for connecting applications, servers and tools through MCP. Explore the architecture, package products and emerging developer documentation.</p><div class="actions"><a class="button" href="#start">Get started</a><a href="{REPOSITORY}">View on GitHub ↗</a></div></div>
<section id="start"><h2>Get started</h2><p class="muted intro">The SDK is an integrated development candidate. Its APIs, dependency graph and distribution have not been released or frozen.</p><div class="columns"><article class="card"><h3>1. Choose your role</h3><p>Use the server products to expose capabilities, the client products to connect to servers, or both for in-process integration.</p></article><article class="card"><h3>2. Explore an example</h3><p>The in-process consumer demonstrates a client and server using a host-supplied principal.</p><a href="{REPOSITORY}/tree/{SDK_SOURCE}/Examples/InProcessClient">View example source →</a></article><article class="card"><h3>3. Inspect the wire model</h3><p>Understand exact JSON, request identities and schema-based projections in the protocol module.</p>{guide}</article></div></section>
<section id="architecture"><h2>Architecture</h2><p class="muted intro">The SDK keeps protocol values separate from the client and server. Transports connect those roles; optional products add authorization, tasks, skills, apps and diagnostics.</p><div class="columns"><article class="card"><h3>Protocol</h3><p>Shared wire values and the frozen protocol schema.</p></article><article class="card"><h3>Client &amp; server</h3><p>Request handling and capability integration, with explicit ownership.</p></article><article class="card"><h3>Transport &amp; extensions</h3><p>Choose in-process, stdio or HTTP integration and add only the products you need.</p></article></div></section>
<section id="guides"><h2>Developer guides</h2><p class="muted intro">Practical introductions for the development preview, based on public SDK consumers.</p><div class="columns"><article class="card"><h3>Build a server</h3><p>Prepare providers, a bounded catalog and host-owned transport.</p><a href="{BASE}/guides/building-your-first-server/">Read the server guide →</a></article><article class="card"><h3>Connect a client</h3><p>Discover capabilities, call tools and own each exchange.</p><a href="{BASE}/guides/connecting-native-client/">Read the client guide →</a></article><article class="card"><h3>Choose a transport</h3><p>Compare in-process, STDIO and HTTP integration boundaries.</p><a href="{BASE}/guides/choosing-a-transport/">Read the transport guide →</a></article></div></section>
<section id="source-docs"><h2>Explore the documentation source</h2><p class="muted intro">These commit-pinned Markdown files are source documentation on GitHub. They are not a compiled DocC API reference; native references are still in preparation.</p><div class="columns"><article class="card"><h3>Protocol overview</h3><p>Explore the exact JSON model, frozen schema and module topics.</p><a href="{DOC_BLOB}/MCPProtocol.md">Read the MCPProtocol overview →</a></article><article class="card"><h3>Understanding the wire model</h3><p>Learn how values, envelopes and schema projections fit together.</p><a href="{DOC_BLOB}/UnderstandingWireModel.md">Read the guide source →</a></article><article class="card"><h3>Generated wire reference</h3><p>Browse source pages for the generated wire definitions and aliases.</p><a href="{DOC_TREE}/GeneratedWireReference">Browse the reference source →</a></article></div><p>Examples at the SDK source baseline: <a href="{REPOSITORY}/tree/{SDK_SOURCE}/Examples/InProcessClient">in-process client</a>, <a href="{REPOSITORY}/tree/{SDK_SOURCE}/Examples/StdioServer">stdio server</a>, and <a href="{REPOSITORY}/tree/{SDK_SOURCE}/Examples/HTTPServer">HTTP server</a>.</p></section>
<section id="products"><h2>Explore the products</h2><p class="muted intro">Twenty library products are present in this development source. API references will appear here as they are ready for publication.</p>{''.join(groups)}</section>
<section id="platforms"><h2>Platforms</h2><p class="muted intro">The package declares macOS 15 and iOS 18 minimums. Linux on ARM64 and x86_64 is a qualification target. Actual platform and dependency admission remain in progress.</p><div class="notice"><strong>Transport scope:</strong> stdio products target macOS and Linux. Mobile HTTP server integration is intended for a foreground session; continuous background service is not promised.</div></section>
</main><footer><div class="wrap"><p>Development preview · No SDK release or API freeze is implied.</p><p>SDK source <a href="{REPOSITORY}/tree/{SDK_SOURCE}"><code>{SDK_SOURCE[:12]}</code></a> · Documentation build <code>{html.escape(commit[:12])}</code> · <a href="{BASE}/build-info.json">Build information</a></p></div></footer></body></html>'''

GUIDES={
 'building-your-first-server': 'BuildingYourFirstServer.md',
 'connecting-native-client': 'ConnectingNativeClient.md',
 'choosing-a-transport': 'ChoosingATransport.md',
}

def inline_markdown(value):
 pattern=re.compile(r'(`[^`]+`|\[[^\]]+\]\(https://[^\s)]+\))')
 parts=[]; start=0
 for match in pattern.finditer(value):
  parts.append(html.escape(value[start:match.start()])); token=match.group()
  if token.startswith('`'): parts.append('<code>'+html.escape(token[1:-1])+'</code>')
  else:
   label,url=token[1:].split('](',1);parts.append('<a href="'+html.escape(url[:-1],quote=True)+'">'+html.escape(label)+'</a>')
  start=match.end()
 parts.append(html.escape(value[start:]));return ''.join(parts)

def render_guide(path):
 lines=path.read_text(encoding='utf-8').splitlines()
 if not lines or not lines[0].startswith('# '):raise ValueError('guide needs a title')
 title=lines[0][2:]; blocks=[]; paragraph=[]; items=[]
 def flush_paragraph():
  if paragraph: blocks.append('<p>'+inline_markdown(' '.join(paragraph))+'</p>');paragraph.clear()
 def flush_items():
  if items: blocks.append('<ol>'+''.join('<li>'+inline_markdown(v)+'</li>' for v in items)+'</ol>');items.clear()
 for line in lines[1:]+['']:
  if not line.strip(): flush_paragraph();flush_items();continue
  if line.startswith('## '): flush_paragraph();flush_items();blocks.append('<h2>'+inline_markdown(line[3:])+'</h2>')
  elif re.match(r'^\d+\. ',line): flush_paragraph();items.append(re.sub(r'^\d+\. ','',line))
  elif line.startswith('> '): flush_paragraph();flush_items();blocks.append('<div class="notice">'+inline_markdown(line[2:])+'</div>')
  else: flush_items();paragraph.append(line)
 return f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><link rel="icon" href="{ICON}"><title>{html.escape(title)} — Swift MCP SDK</title><style>{STYLE}</style></head><body><a class="skip" href="#main">Skip to content</a><header><div class="wrap top"><a class="brand" href="{BASE}/"><span class="mark">◆</span> Swift MCP SDK</a><nav aria-label="Primary"><a href="{BASE}/#guides">All guides</a><a href="{REPOSITORY}">GitHub ↗</a></nav></div></header><main id="main" class="wrap"><div class="hero"><span class="badge">Development preview · Guide</span><h1>{html.escape(title)}</h1></div><article class="intro">{''.join(blocks)}</article></main><footer><div class="wrap">Development preview · No SDK release or API freeze is implied.</div></footer></body></html>'''

def validate(site):
 forbidden=(b'file:///',b'/Users/',b'/private/tmp/',b'-----BEGIN PRIVATE KEY-----',b'-----BEGIN OPENSSH PRIVATE KEY-----')
 secrets=(re.compile(rb'ghp_[A-Za-z0-9]{36,}'),re.compile(rb'github_pat_[A-Za-z0-9_]{40,}'),re.compile(rb'AKIA[0-9A-Z]{16}'))
 for p in site.rglob('*'):
  if p.is_symlink():raise ValueError('site contains symlink: '+str(p.relative_to(site)))
  if p.name in {'.git','.env','.netrc','Package.resolved'} or p.suffix.lower() in {'.swift','.log','.pem','.key','.p12','.sqlite','.db'}:raise ValueError('private source or evidence file: '+str(p.relative_to(site)))
  if p.is_file():
   raw=p.read_bytes()
   if any(x in raw for x in forbidden) or any(x.search(raw) for x in secrets):raise ValueError('local path or credential marker: '+str(p.relative_to(site)))
   if p.suffix=='.html':
    parser=Links();parser.feed(raw.decode('utf-8'))
    for link in parser.urls:
     u=urllib.parse.urlsplit(link)
     if u.scheme or u.netloc or not u.path:continue
     if u.path.startswith('/'):
      if not (u.path==BASE or u.path.startswith(BASE+'/')):raise ValueError('missing hosting prefix: '+u.path)
      target=site/u.path.removeprefix(BASE).lstrip('/')
     else:target=p.parent/u.path
     target=target.resolve()
     if target!=site.resolve() and site.resolve() not in target.parents:raise ValueError('escaping link: '+link)
     if target.is_dir():target=target/'index.html'
     if not target.is_file():raise ValueError('missing linked file: '+link)
 return True

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True);p.add_argument('--reference',action='append',default=[],metavar='MODULE=ARCHIVE');p.add_argument('--allow-reviewed-native-renderer',action='store_true');args=p.parse_args()
 if args.output.exists():raise ValueError('output must be a new directory')
 if git('status','--porcelain'):raise ValueError('publication source is dirty')
 source=git('rev-parse','HEAD'); references={}
 for item in args.reference:
  name,sep,path=item.partition('=')
  if not sep or name not in PRODUCTS or name in references:raise ValueError('unknown or duplicate reference')
  archive=Path(path)
  if not archive.is_dir() or archive.is_symlink():raise ValueError('invalid native archive for '+name)
  references[name]=archive
 if references and not args.allow_reviewed_native_renderer:raise ValueError('native renderer review is required before including references')
 args.output.mkdir(parents=True);site=args.output.resolve()
 for name,archive in references.items():
  out=site/name
  subprocess.run(['xcrun','docc','process-archive','transform-for-static-hosting',str(archive),'--output-path',str(out),'--hosting-base-path',BASE.strip('/')+'/'+name],check=True)
  route=out/'documentation'/name.lower()/'index.html'
  if not route.is_file() or (BASE+'/'+name+'/').encode() not in route.read_bytes():raise ValueError('missing module route or hosting base: '+name)
  index=out/'index/index.json'
  if not index.is_file():raise ValueError('missing native navigation index: '+name)
  alias=out/'index/documentation/index.json';alias.parent.mkdir(parents=True,exist_ok=True)
  if alias.exists() and alias.read_bytes()!=index.read_bytes():raise ValueError('conflicting navigation index: '+name)
  alias.write_bytes(index.read_bytes())
  (out/'index.html').write_text(f'<!doctype html><meta charset="utf-8"><meta http-equiv="refresh" content="0; url={BASE}/{name}/documentation/{name.lower()}/"><title>{name} reference</title><a href="{BASE}/{name}/documentation/{name.lower()}/">Open {name} reference</a>\n')
 for slug,filename in GUIDES.items():
  destination=site/'guides'/slug;destination.mkdir(parents=True)
  (destination/'index.html').write_text(render_guide(Path(__file__).resolve().parent/'guides'/filename),encoding='utf-8')
 (site/'index.html').write_text(landing(source,set(references)),encoding='utf-8')
 (site/'404.html').write_text(f'<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><link rel="icon" href="{ICON}"><title>Page not found — Swift MCP SDK</title><h1>Page not found</h1><p><a href="{BASE}/">Return to the developer portal</a></p></html>\n')
 (site/'.nojekyll').write_text('')
 (site/'robots.txt').write_text('User-agent: *\nAllow: /\nSitemap: '+URL+'sitemap.xml\n')
 urls=[URL]+[URL+'guides/'+slug+'/' for slug in sorted(GUIDES)]+[URL+n+'/documentation/'+n.lower()+'/' for n in sorted(references)]
 (site/'sitemap.xml').write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'+''.join('<url><loc>'+html.escape(u)+'</loc></url>' for u in urls)+'</urlset>\n')
 info={'status':'development-preview','sdk_source_commit':SDK_SOURCE,'documentation_source_commit':source,'site_base_path':BASE,'published_references':sorted(references),'renderer':'native Swift-DocC' if references else 'not included'}
 (site/'build-info.json').write_text(json.dumps(info,indent=2)+'\n')
 validate(site)
 records=[(p.relative_to(site).as_posix(),sha(p.read_bytes())) for p in sorted(site.rglob('*')) if p.is_file()]
 manifest=''.join(digest+'  '+name+'\n' for name,digest in records)
 (site/'site-manifest.sha256').write_text(manifest)
 print(json.dumps({'status':'PASS_SCOPED','source_commit':source,'sdk_source_commit':SDK_SOURCE,'published_references':sorted(references),'files':len(records)+1,'manifest_sha256':sha(manifest.encode())}))
if __name__=='__main__':main()
