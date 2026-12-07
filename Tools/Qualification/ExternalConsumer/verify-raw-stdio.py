#!/usr/bin/env python3
"""Observe one real STDIO child exchange; this is a framing check, not an engine."""
import argparse,hashlib,json,os,pathlib,subprocess,sys
p=argparse.ArgumentParser();p.add_argument('executable',type=pathlib.Path);p.add_argument('--output-dir',type=pathlib.Path,required=True);a=p.parse_args()
if not __debug__:raise SystemExit('assertions must remain enabled')
exe=a.executable.resolve(strict=True); dest=a.output_dir.resolve(strict=True)
assert exe.is_file() and os.access(exe,os.X_OK)
request={'jsonrpc':'2.0','id':987,'method':'tools/list','params':{'_meta':{'io.modelcontextprotocol/protocolVersion':'2026-07-28','io.modelcontextprotocol/clientCapabilities':{}}}}
proc=subprocess.Popen([str(exe),'--server'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
try:
 out,err=proc.communicate((json.dumps(request,separators=(',',':'))+'\n').encode(),timeout=120)
except subprocess.TimeoutExpired:
 proc.terminate()
 try:out,err=proc.communicate(timeout=10)
 except subprocess.TimeoutExpired:proc.kill();out,err=proc.communicate()
 for name,data in [('raw-stdio.stdout',out),('raw-stdio.stderr',err)]:
  with (dest/name).open('xb') as f:f.write(data)
 print(json.dumps({'status':'HARNESS_TIMEOUT','exit':proc.returncode}));sys.exit(1)
for name,data in [('raw-stdio.stdout',out),('raw-stdio.stderr',err)]:
 with (dest/name).open('xb') as f:f.write(data)
assert proc.returncode==0, f'child exit {proc.returncode}'
assert out.endswith(b'\n') and len(out)<=1048576
lines=out.splitlines(); frames=[json.loads(line) for line in lines]
assert len(frames)==1 and frames[0].get('jsonrpc')=='2.0' and frames[0].get('id')==987 and 'result' in frames[0]
names={x['name'] for x in frames[0]['result']['tools']};assert names=={'slow-pair','fast-pair','wait-for-cancel'}
assert b'STDIO_SERVER_READY' in err and b'STDIO_SERVER_STOPPED phase=stopped' in err
assert b'STDIO_SERVER_' not in out
print(json.dumps({'status':'PASS','exit':proc.returncode,'protocol_lines':len(lines),'diagnostics_separate':True,
 'stdout_sha256':hashlib.sha256(out).hexdigest(),'stderr_sha256':hashlib.sha256(err).hexdigest()},sort_keys=True))
