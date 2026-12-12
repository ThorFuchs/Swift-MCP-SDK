#!/usr/bin/env python3
"""Run isolated synthetic HTTPS issuers for the public-API SDK consumer."""
import argparse,base64,hashlib,http.server,json,os,pathlib,socket,ssl,subprocess,sys,threading,urllib.parse
p=argparse.ArgumentParser();p.add_argument('executable',type=pathlib.Path);p.add_argument('--cert',type=pathlib.Path,required=True);p.add_argument('--key',type=pathlib.Path,required=True);p.add_argument('--output-dir',type=pathlib.Path,required=True);a=p.parse_args()
if not __debug__:raise SystemExit('assertions must remain enabled')
exe=a.executable.resolve(strict=True);cert=a.cert.resolve(strict=True);key=a.key.resolve(strict=True);out=a.output_dir.resolve(strict=True)
assert exe.is_file() and os.access(exe,os.X_OK)
lock=threading.Lock();counts={'one':{'metadata':0,'code':0,'refresh':0,'invalid':0},'two':{'metadata':0,'code':0,'refresh':0,'invalid':0}}
resource=None
class Handler(http.server.BaseHTTPRequestHandler):
 protocol_version='HTTP/1.1'
 def log_message(self,*args):pass
 def respond(self,status,payload):
  body=json.dumps(payload,separators=(',',':')).encode();self.send_response(status);self.send_header('Content-Type','application/json');self.send_header('Content-Length',str(len(body)));self.send_header('Connection','close');self.end_headers();self.wfile.write(body)
 def do_GET(self):
  if self.path!='/.well-known/oauth-authorization-server':self.respond(404,{'error':'not_found'});return
  with lock:counts[self.server.tag]['metadata']+=1
  issuer=self.server.issuer
  self.respond(200,{'issuer':issuer,'authorization_endpoint':issuer+'/authorize','token_endpoint':issuer+'/token','response_types_supported':['code'],'code_challenge_methods_supported':['S256'],'token_endpoint_auth_methods_supported':['none'],'authorization_response_iss_parameter_supported':True,'scopes_supported':['read','write']})
 def do_POST(self):
  if self.path!='/token':self.respond(404,{'error':'not_found'});return
  try:
   size=int(self.headers.get('Content-Length','0'));assert 0<size<=65536
   fields=urllib.parse.parse_qs(self.rfile.read(size).decode(),strict_parsing=True)
   assert all(len(v)==1 for v in fields.values())
   def one(k):return fields[k][0]
   tag=self.server.tag; assert one('client_id')=='synthetic-'+tag and one('resource')==resource
   grant=one('grant_type')
   if grant=='authorization_code':
    claimed,challenge,scope=one('code').split('|',2);assert claimed==tag
    actual=base64.urlsafe_b64encode(hashlib.sha256(one('code_verifier').encode()).digest()).decode().rstrip('=')
    assert actual==challenge and one('redirect_uri')=='http://127.0.0.1:49152/callback'
    access='synthetic-'+tag+('-write' if 'write' in scope.split() else '-read')
    with lock:counts[tag]['code']+=1
    self.respond(200,{'access_token':access,'token_type':'Bearer','expires_in':3600,'refresh_token':'synthetic-refresh-'+tag})
   elif grant=='refresh_token':
    assert one('refresh_token')=='synthetic-refresh-'+tag
    with lock:counts[tag]['refresh']+=1
    self.respond(200,{'access_token':'synthetic-'+tag+'-refresh','token_type':'Bearer','expires_in':3600})
   else:raise ValueError('unsupported grant')
  except (AssertionError,KeyError,ValueError,UnicodeError):
   with lock:counts[self.server.tag]['invalid']+=1
   self.respond(400,{'error':'invalid_request'})
class Issuer(http.server.ThreadingHTTPServer):
 daemon_threads=True
 allow_reuse_address=True
 def __init__(self,tag):
  super().__init__(('127.0.0.1',0),Handler);self.tag=tag;self.issuer='https://localhost:'+str(self.server_port)
  context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);context.load_cert_chain(str(cert),str(key));self.socket=context.wrap_socket(self.socket,server_side=True)
 def handle_error(self,request,client_address):pass
servers=[];threads=[];proc=None;outbytes=b'';errbytes=b'';status='FAILURE';reason='not_started'
try:
 for tag in ('one','two'):
  server=Issuer(tag);servers.append(server);t=threading.Thread(target=server.serve_forever,kwargs={'poll_interval':0.1},daemon=True);t.start();threads.append(t)
 with socket.socket() as probe:
  probe.bind(('127.0.0.1',0));port=probe.getsockname()[1]
 resource='https://localhost:'+str(port)+'/mcp'
 env=os.environ.copy();env.update(RC1_TLS_CERT=str(cert),RC1_TLS_KEY=str(key),RC1_RESOURCE=resource,RC1_ISSUER_ONE=servers[0].issuer,RC1_ISSUER_TWO=servers[1].issuer)
 proc=subprocess.Popen([str(exe)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,env=env)
 try:outbytes,errbytes=proc.communicate(timeout=300);reason='completed'
 except subprocess.TimeoutExpired:
  reason='harness_timeout';proc.terminate()
  try:outbytes,errbytes=proc.communicate(timeout=10)
  except subprocess.TimeoutExpired:proc.kill();outbytes,errbytes=proc.communicate()
finally:
 for server in servers:server.shutdown();server.server_close()
 for thread in threads:thread.join(timeout=5)
 for name,data in [('https-consumer.stdout',outbytes),('https-consumer.stderr',errbytes)]:
  with (out/name).open('xb') as f:f.write(data)
 metrics={'counts':counts,'child_exit':proc.returncode if proc else None,'reason':reason,'issuer_threads_joined':all(not t.is_alive() for t in threads)}
 with (out/'https-issuer-metrics.json').open('x') as f:json.dump(metrics,f,sort_keys=True,indent=2);f.write('\n')
if reason!='completed' or not proc or proc.returncode!=0:print(json.dumps(metrics));sys.exit(1)
assert all(not t.is_alive() for t in threads)
assert counts['one']['metadata']>=1 and counts['one']['code']==2 and counts['one']['refresh']==1 and counts['one']['invalid']==0
assert counts['two']['metadata']>=1 and counts['two']['code']==1 and counts['two']['refresh']==0 and counts['two']['invalid']==0
assert b'HTTPS_OAUTH tls=verified invalidTrust=rejected discovery=ok pkce=verified bearer=ok isolation=ok' in outbytes
assert b'HTTPS_OAUTH scopeStepUp=bounded refresh=ok store=host-owned issuerMigration=ok shutdown=joined' in outbytes
assert b'HTTPS_CANCELLATION provider=cancelled requestOwners=zero recovery=ok shutdown=joined' in outbytes
assert outbytes.splitlines().count(b'HTTPS_AUTHORITY establishedStepUp=retired automaticReplay=0 freshClient=ok writeExecutions=3')==1
assert outbytes.splitlines().count(b'HTTPS_H5 modes=json,sse metadata=exact mirrors=ok progress=0,1 resources=typed prompts=typed signOut=retired')==1
assert b'synthetic-one-read' not in outbytes+errbytes and b'synthetic-one-write' not in outbytes+errbytes and b'synthetic-refresh' not in outbytes+errbytes
print(json.dumps({'status':'PASS','exit':proc.returncode,'issuer_counts':counts,'issuer_threads_joined':True,'stdout_sha256':hashlib.sha256(outbytes).hexdigest(),'stderr_sha256':hashlib.sha256(errbytes).hexdigest()},sort_keys=True))
