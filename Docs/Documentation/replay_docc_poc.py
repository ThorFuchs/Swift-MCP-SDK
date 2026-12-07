import argparse, json, pathlib, shutil, subprocess
parser=argparse.ArgumentParser(description='Build a four-module DocC proof from previously extracted graphs.')
parser.add_argument('--source-root', type=pathlib.Path, required=True)
parser.add_argument('--graph-root', type=pathlib.Path, required=True)
parser.add_argument('--output', type=pathlib.Path, required=True)
args=parser.parse_args()
poc=args.output.resolve()
poc.mkdir(exist_ok=False)
source=args.source_root.resolve()/'Sources'
graphs=args.graph_root.resolve()
modules=['MCPProtocol','MCPServer','MCPClient','MCPStdio']
links={'MCPServer':['MCPProtocol/WireCodec'], 'MCPClient':['MCPProtocol/RequestID'],
       'MCPStdio':['MCPServer/Server','MCPProtocol/WireCodec']}
dependencies={'MCPProtocol':[], 'MCPServer':['MCPProtocol'], 'MCPClient':['MCPProtocol'],
              'MCPStdio':['MCPProtocol','MCPServer']}
commands=[]
def run(name,args):
    if shutil.disk_usage(poc).free < 8 * 1024**3: raise RuntimeError('disk reserve below 8 GiB')
    cmd=['sandbox-exec','-p','(version 1)(allow default)(deny network-outbound)'] + args
    commands.append({'name':name,'argv':cmd})
    (poc/'commands.json').write_text(json.dumps(commands,indent=2))
    print('START '+name,flush=True)
    with (poc/(name+'.stdout')).open('wb') as stdout, (poc/(name+'.stderr')).open('wb') as stderr:
        result=subprocess.run(cmd,stdout=stdout,stderr=stderr)
    (poc/(name+'.exit')).write_text(str(result.returncode)+'\n')
    print('RESULT '+name+' exit='+str(result.returncode),flush=True)
    if result.returncode: raise SystemExit(result.returncode)
for module in modules:
    catalog=poc/(module+'.docc')
    shutil.copytree(source/module/(module+'.docc'),catalog)
    if links.get(module):
        page=catalog/(module+'.md')
        with page.open('a') as f:
            f.write('\n## Cross-module proof\n\n')
            for link in links[module]: f.write('- ``/'+link+'``\n')
    archive=poc/(module+'.doccarchive')
    cmd=['xcrun','docc','convert',str(catalog),'--additional-symbol-graph-dir',str(graphs/(module+'.symbolgraphs')),
         '--fallback-display-name',module,'--fallback-bundle-identifier','org.swiftmcp.proof.'+module,
         '--no-transform-for-static-hosting','--enable-experimental-external-link-support','--warnings-as-errors',
         '--diagnostics-file',str(poc/(module+'.diagnostics.json')),'--output-path',str(archive)]
    for dependency in dependencies[module]: cmd += ['--dependency',str(poc/(dependency+'.doccarchive'))]
    run(module,cmd)
run('merge',['xcrun','docc','merge'] + [str(poc/(m+'.doccarchive')) for m in modules] +
    ['--synthesized-landing-page-name','Swift MCP SDK','--output-path',str(poc/'Swift-MCP-SDK.doccarchive')])
run('static',['xcrun','docc','process-archive','transform-for-static-hosting',str(poc/'Swift-MCP-SDK.doccarchive'),
    '--output-path',str(poc/'static.doccarchive'),'--hosting-base-path','Swift-MCP-SDK'])
print('DOCC_POC_COMMANDS_COMPLETE',flush=True)
