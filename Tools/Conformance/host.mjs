// SPDX-License-Identifier: Apache-2.0
// Portable observations only; never infer minimum-runtime or bare-metal admission.
import fs from 'node:fs';
import os from 'node:os';

export const ENTRY_KIB = 16 * 1024 * 1024;
export const GUARD_KIB = 4 * 1024 * 1024;

export function availableKiB(paths, stat = fs.statfsSync) {
  if (!paths.length) throw Error('No capacity paths');
  let minimum = Number.MAX_SAFE_INTEGER;
  for (const p of paths) {
    const {bavail,bsize} = stat(p,{bigint:true});
    if (typeof bavail !== 'bigint' || typeof bsize !== 'bigint' || bavail < 0n || bsize <= 0n) throw Error('Invalid filesystem capacity');
    const kib = bavail * bsize / 1024n;
    if (kib > BigInt(Number.MAX_SAFE_INTEGER)) throw Error('Unrepresentable filesystem capacity');
    minimum = Math.min(minimum,Number(kib));
  }
  return minimum;
}

export function osRelease(text) {
  const values = {};
  for (const line of text.split('\n')) {
    if (!line || line.startsWith('#')) continue;
    const match = /^([A-Z_]+)=(.*)$/.exec(line);
    if (!match) continue;
    const [,key,raw] = match;
    if (Object.hasOwn(values,key)) throw Error('Duplicate os-release field: '+key);
    values[key] = raw.replace(/^"(.*)"$/,'$1').replace(/^'(.*)'$/,'$1');
  }
  return values;
}

export function hostSnapshot(exec, {
  platform=process.platform, architecture=process.arch, node=process.version,
  read=p=>fs.readFileSync(p,'utf8'), memory=()=>os.totalmem(),
  cpus=()=>os.availableParallelism(), capacity
}={}) {
  if (!['darwin','linux'].includes(platform)) throw Error('Unsupported conformance host');
  const expected = platform === 'linux'
    ? {x64:'x86_64',arm64:'aarch64'}[architecture]
    : {x64:'x86_64',arm64:'arm64'}[architecture];
  const machine = exec('uname',['-m']);
  if (!expected || machine !== expected) throw Error('Node/machine architecture mismatch');
  if (Number(node.replace(/^v/,'').split('.')[0]) < 24) throw Error('Node.js 24+ required');
  const swift = exec('swift',['--version']);
  if (!/\bSwift version 6\.4\.2\b/.test(swift)) throw Error('Swift 6.4.2 required for this qualification');
  const target = swift.split('\n').find(l=>l.startsWith('Target: '))?.slice(8).trim();
  if (!target || (platform === 'linux' ? target !== expected+'-unknown-linux-gnu' : !target.startsWith(expected+'-apple-macosx'))) {
    throw Error('Swift target/host mismatch');
  }
  const common = {platform,architecture,machine_architecture:machine,node,npm:exec('npm',['--version']),
    swift,swift_target:target,fixture_deployment_target:'macOS 15 (manifest)',
    memory_bytes:memory(),cpu_count:cpus(),free_kib:capacity()};
  if (platform === 'darwin') {
    const version = exec('sw_vers',['-productVersion']);
    if (Number(version.split('.')[0]) < 15) throw Error('macOS 15+ required');
    return {...common,os:exec('sw_vers',[]),xcode:exec('xcodebuild',['-version']),
      memory_pressure:exec('memory_pressure',[]),memory_pressure_source:'memory_pressure'};
  }
  const release = read('/etc/os-release'), fields = osRelease(release);
  if (fields.ID !== 'ubuntu' || fields.VERSION_ID !== '24.04') throw Error('Ubuntu 24.04 required');
  let pressure=null, source='unavailable';
  try { pressure=read('/proc/pressure/memory').trim(); source='/proc/pressure/memory'; }
  catch(e) { if (!['ENOENT','EACCES','EPERM'].includes(e.code)) throw e; }
  return {...common,os:release.trim(),kernel:exec('uname',['-r']),xcode:null,
    xcode_not_applicable:true,memory_pressure:pressure,memory_pressure_source:source};
}

export function activeSwiftProcesses(text) {
  return text.split('\n').map(l=>l.trim()).filter(Boolean).map(line=>{
    const match=/^(\d+)\s+(.+)$/.exec(line);
    if (!match) throw Error('Unparseable process inventory');
    return {pid:Number(match[1]),command:match[2].split('/').at(-1)};
  }).filter(p=>/^(swift|swiftc|swift-build|swift-test|swift-frontend|swift-package|llbuild|xcodebuild)$/.test(p.command));
}
