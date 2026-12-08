// SPDX-License-Identifier: Apache-2.0
// Orchestration and evidence only: all protocol scenarios are run by the pinned official CLI.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {spawn, spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {parse as parseYAML} from 'yaml';
import {matchesScenario, classifyChecks, diagnosticsNeedHold, assessLeg} from './results.mjs';
import {availableKiB,hostSnapshot,activeSwiftProcesses,ENTRY_KIB,GUARD_KIB} from './host.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
process.chdir(root); process.umask(0o077);
const argv = process.argv.slice(2), mode = argv.shift();
const allowed = ['server','client','extensions','all','smoke'];
if (!allowed.includes(mode)) { console.error('usage: Scripts/conformance.sh {server|client|extensions|all|smoke} [debug|release]'); process.exit(64); }
const configuration = argv.shift() ?? 'debug';
if (!['debug','release'].includes(configuration) || argv.length) { console.error('configuration must be debug or release'); process.exit(64); }
const revision = '2026-07-28', upstream = 'f44482ba17df816d3176962a11cdf36aec9bda00';
const reference = path.join(root,'Reference/Conformance/requirements', `${revision}.yaml`);
const installed = path.join(root,'Tools/Conformance/node_modules/@modelcontextprotocol/conformance');
const referee = path.join(root,'Tools/Conformance/node_modules/.bin/conformance');
const pkg = path.join(root,'Tools/Conformance/SwiftFixture');
const rootLock = path.join(root,'Package.resolved'), fixtureLock = path.join(pkg,'Package.resolved');
const hash = p => crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const sha = p => hash(path.join(root,p));
function exec(cmd,args,options={}) { const r=spawnSync(cmd,args,{encoding:'utf8',...options}); if(r.status!==0) throw new Error(`${cmd} ${args.join(' ')} failed: ${r.stderr || r.error || r.status}`); return r.stdout.trim(); }
function available() { return availableKiB([root,pkg,...[path.join(root,'.build'),path.join(pkg,'.build')].filter(p=>fs.existsSync(p))]); }
function noOtherSwift() {
  const found=activeSwiftProcesses(exec('ps',['-axo','pid=,comm=']));
  if(found.length) throw new Error(`Concurrent Swift process detected: ${found.map(p=>p.pid+':'+p.command).join('; ')}`);
}
function mkdir(p) { fs.mkdirSync(p,{recursive:true,mode:0o700}); }
function save(p,value) { fs.writeFileSync(p,JSON.stringify(value,null,2)+'\n',{mode:0o600}); }
function readjson(p) { return JSON.parse(fs.readFileSync(p,'utf8')); }
if (!fs.existsSync(referee)) throw new Error('Pinned referee missing: run npm ci --ignore-scripts --no-audit --no-fund in Tools/Conformance');
if (readjson(path.join(installed,'package.json')).version !== '0.2.0-alpha.12') throw new Error('Unexpected installed referee version');
if (hash(reference) !== 'ae2f4f6210fd729e2e318edd5bbfa31a43cee0bc608e48052fa26dbf1d939b57' || hash(path.join(installed,'requirements',`${revision}.yaml`)) !== hash(reference)) throw new Error('Frozen requirements differ from pinned referee');
const rootRows=readjson(rootLock).pins, fixturePins=readjson(fixtureLock).pins;
const rootPins=new Map(rootRows.map(p=>[p.identity,p]));
if(rootPins.size!==rootRows.length || new Set(fixturePins.map(p=>p.identity)).size!==fixturePins.length) throw Error('Duplicate pin identity');
for(const pin of fixturePins) {
  const expected=rootPins.get(pin.identity);
  if(!expected || pin.kind!==expected.kind || pin.location!==expected.location ||
     pin.state.version!==expected.state.version || pin.state.revision!==expected.state.revision) {
    throw Error(`Fixture dependency differs from root lock: ${pin.identity}`);
  }
}
if(fixturePins.length!==rootRows.length) throw Error('Fixture pin inventory differs from root');
if(process.platform==='linux' && process.env.MCP_CONFORMANCE_LINUX_SUPERVISOR!=='1') throw Error('Use Scripts/conformance.sh for Linux ownership supervision');
const host=hostSnapshot(exec,{capacity:available});
if(host.free_kib<ENTRY_KIB) throw Error('Insufficient conformance entry capacity: 16 GiB required');
noOtherSwift();
if(exec('git',['status','--porcelain','--untracked-files=normal'])) throw Error('Clean exact conformance candidate required');
const requirements=parseYAML(fs.readFileSync(reference,'utf8'));
if (requirements.server.length!==37 || requirements.client.length!==32 || requirements.not_scored.filter(x=>x.leg==='server').length!==13 || requirements.not_scored.filter(x=>x.leg==='client').length!==7) throw new Error('Frozen requirements counts differ');
let interrupted = null;
const ownedCommands = new Set(), ownedFixtures = new Set();
for (const signal of ['SIGINT','SIGTERM']) process.on(signal, () => {
  interrupted = signal;
  for (const child of ownedCommands) { try { process.kill(-child.pid, signal); } catch {} }
  for (const child of ownedFixtures) { try { child.kill('SIGTERM'); } catch {} }
});
const stamp=new Date().toISOString().replace(/[:.]/g,'-');
const out=path.join(root,'.build/conformance',`${stamp}-${mode}-${configuration}`); mkdir(out);
const manifest={schema:'mcp-conformance-run-v1',mode,configuration,started:new Date().toISOString(),sdk:{commit:exec('git',['rev-parse','HEAD']),tree:exec('git',['rev-parse','HEAD^{tree}']),tracked_changes:exec('git',['status','--porcelain','--untracked-files=normal'])}, requirements:{revision,sha256:hash(reference),git_blob:exec('git',['hash-object',reference]),official_package_sha256:hash(path.join(installed,'requirements',`${revision}.yaml`))}, referee:{version:'0.2.0-alpha.12',upstream_commit:upstream,package_lock_sha256:sha('Tools/Conformance/package-lock.json'),installed_package_sha256:hash(path.join(installed,'package.json')),installed_executable_sha256:hash(path.join(installed,'dist/index.js'))}, dependencies:{root_lock_sha256:hash(rootLock),fixture_lock_sha256:hash(fixtureLock),root:readjson(rootLock).pins,fixture:readjson(fixtureLock).pins},host,execution_guards:{entry_kib:ENTRY_KIB,live_kib:GUARD_KIB,linux_outer_supervisor:process.platform==='linux'},commands:[]};
save(path.join(out,'run-manifest.json'),manifest);
async function run(command,args,dir,label,extra={}) {
  if(interrupted)throw Error(`Interrupted by ${interrupted}`);
  if(available()<GUARD_KIB)throw Error('Insufficient capacity before command');
  mkdir(dir); const stdout=fs.openSync(path.join(dir,`${label}.stdout`),'w',0o600), stderr=fs.openSync(path.join(dir,`${label}.stderr`),'w',0o600);
  const entry={command:[command,...args],started:new Date().toISOString(),cwd:root}; manifest.commands.push(entry); save(path.join(out,'run-manifest.json'),manifest);
  const child=spawn(command,args,{cwd:root,env:{...process.env,...extra},stdio:['ignore',stdout,stderr],detached:true});
  ownedCommands.add(child);
  let escalation;
  const stop = reason => {
    if(entry.guard_failure) return;
    entry.guard_failure=reason;
    try{process.kill(-child.pid,'SIGINT');}catch(e){if(e.code!=='ESRCH')entry.guard_signal_error=String(e);}
    escalation=setTimeout(()=>{try{process.kill(-child.pid,'SIGKILL');}catch(e){if(e.code!=='ESRCH')entry.guard_signal_error=String(e);}},10000);
  };
  const timer=setInterval(()=>{
    try{if(available()<GUARD_KIB)stop('disk_guard');}catch{stop('capacity_observation_failed');}
  },1000);
  let result; try { result=await new Promise((resolve,reject)=>{child.once('error',reject);child.once('exit',(code,signal)=>resolve({code,signal}));}); } finally {clearInterval(timer);clearTimeout(escalation);ownedCommands.delete(child);fs.closeSync(stdout);fs.closeSync(stderr);}
  Object.assign(entry,result,{finished:new Date().toISOString()});save(path.join(out,'run-manifest.json'),manifest);if(interrupted)throw Error(`Interrupted by ${interrupted}`);return result.code===0 && !result.signal && !entry.guard_failure;
}
function allChecks(dir) {
  let found=[]; if(!fs.existsSync(dir)) return found;
  for(const entry of fs.readdirSync(dir,{withFileTypes:true})) { const p=path.join(dir,entry.name); if(entry.isDirectory()) found.push(...allChecks(p)); else if(entry.name==='checks.json') found.push(p); }
  return found;
}
function summarize(leg,dir,formal=true) {
  const expected=formal?[...requirements[leg].map(name=>({name,classification:'REQUIRED'})),...requirements.not_scored.filter(x=>x.leg===leg).map(x=>({name:x.scenario,classification:'NOT_SCORED',reason:x.reason}))]:[];
  const files=allChecks(dir); const results=[];
  for(const item of expected) {
    const matches=files.filter(f=>{ const rel=path.relative(dir,path.dirname(f)).replaceAll('\\','/'); return matchesScenario(rel,leg,item.name); });
    if(matches.length!==1) {results.push({...item,status:matches.length?'HARNESS_ERROR':'SKIPPED',checks_files:matches.length});continue;}
    let classification;try{classification=classifyChecks(readjson(matches[0]));}catch{classification={status:'HARNESS_ERROR'};}
    results.push({...item,...classification,path:path.relative(out,matches[0])});
  }
  const summary={leg,expected:expected.length,required:expected.filter(x=>x.classification==='REQUIRED').length,not_scored:expected.filter(x=>x.classification==='NOT_SCORED').length,results};save(path.join(out,leg,'summary.json'),summary);return summary;
}
async function build(product) { noOtherSwift(); if(available()<GUARD_KIB) throw Error('Insufficient free disk space');if(!await run('swift',['build','-c',configuration,'-j','2','--disable-automatic-resolution','--package-path',pkg,'--product',product],path.join(out,'build'),product)) throw Error(`${product} build failed`);const bin=exec('swift',['build','-c',configuration,'--disable-automatic-resolution','--package-path',pkg,'--show-bin-path']);return path.join(bin,product); }
async function serverFixture(bin,body,dir=path.join(out,'server')) {
  mkdir(dir);const ready=path.join(dir,'ready.json'), nonce=crypto.randomBytes(24).toString('hex');
  const err=fs.openSync(path.join(dir,'fixture.stderr'),'w',0o600);const child=spawn(bin,['--host','127.0.0.1','--port','0','--ready-file',ready,'--nonce',nonce],{cwd:root,stdio:['ignore','ignore',err]});
  ownedFixtures.add(child);let exit,spawnError;
  child.on('exit',(code,signal)=>{exit={code,signal};});
  child.on('error',error=>{spawnError=String(error);});
  try {const until=Date.now()+180000;while(!fs.existsSync(ready)){
    if(spawnError)throw Error('fixture spawn failed: '+spawnError);
    if(exit)throw Error(`fixture exited before readiness: ${JSON.stringify(exit)}`);
    if(interrupted)throw Error(`Interrupted by ${interrupted}`);
    if(available()<GUARD_KIB)throw Error('Insufficient fixture readiness capacity');
    if(Date.now()>until)throw Error('fixture readiness timeout');
    await new Promise(r=>setTimeout(r,100));
  }
    const v=readjson(ready),url=new URL(v.url);const schema=fs.readFileSync('Sources/MCPProtocol/WireProjection.swift','utf8').match(/public static let sha256 = "([0-9a-f]{64})"/)[1];
    if(v.nonce!==nonce||v.pid!==child.pid||v.protocolVersion!==revision||v.readinessSchema!=='swift-mcp-fixture-ready-v2'||v.schemaSHA256!==schema||url.protocol!=='http:'||url.hostname!=='127.0.0.1'||!url.port||url.pathname!=='/mcp'||url.search||url.hash||url.username||url.password)throw Error('fixture readiness record invalid');
    return await body(v.url);
  } finally {
    let forced=false;
    if(!exit&&!spawnError)child.kill('SIGTERM');
    for(let i=0;i<600&&!exit&&!spawnError;i++)await new Promise(r=>setTimeout(r,100));
    if(!exit&&!spawnError){
      forced=true;child.kill('SIGKILL');
      // Record actual post-escalation join, never treat a forced exit as clean.
      for(let i=0;i<100&&!exit&&!spawnError;i++)await new Promise(r=>setTimeout(r,100));
    }
    ownedFixtures.delete(child);fs.closeSync(err);
    const log=fs.readFileSync(path.join(dir,'fixture.stderr'),'utf8');
    const shutdown={fixture:path.relative(out,dir),...exit,spawn_error:spawnError??null,
      forced,process_joined:exit!==undefined,
      joined_and_zero:!!exit&&!forced&&/FIXTURE_STOPPED started=2 joined=2 active=0/.test(log)};
    (manifest.server_shutdowns??=[]).push(shutdown);save(path.join(out,'run-manifest.json'),manifest);
    if(spawnError||forced||!exit||exit.code!==0||!shutdown.joined_and_zero)throw Error('fixture shutdown or ownership verification failed');
  }
}
function extensionResult(leg,scenario,dir,passed) {
  const files=allChecks(path.join(dir,'results'));if(files.length!==1)return {leg,scenario,status:'HARNESS_ERROR',checks:files.map(x=>path.relative(out,x))};
  try {return {leg,scenario,...classifyChecks(readjson(files[0]),passed),path:path.relative(out,files[0])};}catch{return {leg,scenario,status:'HARNESS_ERROR'};}
}
const serverExtensions=['sep-2640-skills-enumeration','sep-2640-skills-manifest','sep-2640-skills-directory'];
const clientExtensions=['sep-2640-client-no-prefetch','sep-2640-client-verify-digest','sep-2640-client-verify-size','sep-2640-client-verify-frontmatter'];
let ok=true, hold=false, serverBin,clientBin; const extensionResults=[];
try {
  for (const [label,packagePath] of [['root',root],['fixture',pkg]]) { const graph=exec('swift',['package','--package-path',packagePath,'--disable-automatic-resolution','show-dependencies','--format','json']); const file=path.join(out,`${label}-dependency-graph.json`);fs.writeFileSync(file,graph+'\n',{mode:0o600});manifest.dependencies[`${label}_graph_sha256`]=hash(file); }
  if(['all','server','extensions','smoke'].includes(mode)) serverBin=await build('SwiftConformanceServer');
  if(['all','client','extensions','smoke'].includes(mode)) clientBin=await build('SwiftConformanceClient');
  if(['all','server','smoke'].includes(mode)) await serverFixture(serverBin,async url=>{
    const dir=path.join(out,'server');let args=['server','--url',url,...(mode==='smoke'?['--scenario','server-stateless','--spec-version',revision]:['--requirements',revision]),'--output-dir',path.join(dir,'results'),'--timeout','90000'];ok=(await run(referee,args,dir,'referee'))&&ok;if(mode!=='smoke')summarize('server',path.join(dir,'results'));
  });
  if(['all','client','smoke'].includes(mode)) {noOtherSwift();const dir=path.join(out,'client');let args=['client','--command',clientBin,...(mode==='smoke'?['--scenario','tools_call','--spec-version',revision]:['--requirements',revision]),'--output-dir',path.join(dir,'results'),'--timeout','180000'];ok=(await run(referee,args,dir,'referee'))&&ok;if(mode!=='smoke')summarize('client',path.join(dir,'results'));}
  if(['all','extensions'].includes(mode)) {
    await serverFixture(serverBin,async url=>{for(const scenario of serverExtensions){const dir=path.join(out,'extensions/server',scenario);let passed=await run(referee,['server','--url',url,'--scenario',scenario,'--spec-version',revision,'--force','--output-dir',path.join(dir,'results'),'--timeout','90000'],dir,'referee');extensionResults.push(extensionResult('server',scenario,dir,passed));}},path.join(out,'extensions/server-fixture'));
    for(const scenario of clientExtensions){noOtherSwift();const dir=path.join(out,'extensions/client',scenario);let passed=await run(referee,['client','--command',clientBin,'--scenario',scenario,'--spec-version',revision,'--force','--output-dir',path.join(dir,'results'),'--timeout','180000'],dir,'referee');extensionResults.push(extensionResult('client',scenario,dir,passed));}
  }
  if(['all','extensions'].includes(mode)){save(path.join(out,'extensions','summary.json'),{classification:'additional_diagnostics',results:extensionResults});if(diagnosticsNeedHold(extensionResults,serverExtensions.length+clientExtensions.length))hold=true;}
  for(const leg of ['server','client']) {const p=path.join(out,leg,'summary.json');if(fs.existsSync(p)){const summary=readjson(p);if(summary.results.some(x=>x.classification==='REQUIRED'&&['FAILURE','HARNESS_ERROR','SKIPPED'].includes(x.status)))ok=false;if(summary.results.some(x=>x.classification==='NOT_SCORED'&&!['SUCCESS','WARNING'].includes(x.status)))hold=true;}}
  if(exec('git',['rev-parse','HEAD'])!==manifest.sdk.commit || exec('git',['rev-parse','HEAD^{tree}'])!==manifest.sdk.tree ||
     exec('git',['status','--porcelain','--untracked-files=normal']) || hash(rootLock)!==manifest.dependencies.root_lock_sha256 ||
     hash(fixtureLock)!==manifest.dependencies.fixture_lock_sha256) throw Error('Candidate or lock changed during conformance');
  manifest.source_and_locks_unchanged=true;
} catch(e) {ok=false;manifest.harness_error=String(e);console.error(String(e));}
manifest.finished=new Date().toISOString();manifest.disposition=!ok?'FAILURE':hold?'HOLD':'SUCCESS';save(path.join(out,'run-manifest.json'),manifest);
const summaries={};for(const leg of ['server','client']) {const p=path.join(out,leg,'summary.json');if(fs.existsSync(p))summaries[leg]=readjson(p);}
const counts={};for(const [leg,summary] of Object.entries(summaries)){counts[leg]={};for(const item of summary.results){const key=`${item.classification}:${item.status}`;counts[leg][key]=(counts[leg][key]??0)+1;}}
const formal={server:assessLeg(summaries.server,37,13),client:assessLeg(summaries.client,32,7)};
save(path.join(out,'final-summary.json'),{disposition:manifest.disposition,mode,configuration,counts,summaries,formal,
  additional_diagnostics:extensionResults,server_shutdowns:manifest.server_shutdowns??[],harness_error:manifest.harness_error??null,admission:'NOT_ASSESSED'});console.log(`Conformance ${manifest.disposition}: ${out}`);process.exit(ok&&!hold?0:1);
