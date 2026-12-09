// SPDX-License-Identifier: Apache-2.0
import test from 'node:test';
import assert from 'node:assert/strict';
import {availableKiB,osRelease,hostSnapshot,activeSwiftProcesses,ENTRY_KIB,GUARD_KIB} from './host.mjs';

function environment(platform,architecture,machine,target,extra={}) {
  const commands = [];
  const exec = (command,args) => {
    commands.push(command);
    const key=[command,...args].join(' ');
    const responses={'uname -m':machine,'uname -r':'test-kernel','npm --version':'11.0.0',
      'swift --version':'Swift version 6.4.2 (fixture)\nTarget: '+target,
      'sw_vers -productVersion':'27.3','sw_vers':'ProductVersion: 27.3',
      'xcodebuild -version':'Xcode 27.2','memory_pressure':'fixture'};
    if (!(key in responses)) throw Error('Unexpected command '+key);
    return responses[key];
  };
  const options={platform,architecture,node:'v24.0.0',
    read:p=>p==='/etc/os-release'?'ID=ubuntu\nVERSION_ID="24.04"\n':'some avg10=0.00',
    memory:()=>16*1024**3,cpus:()=>4,capacity:()=>ENTRY_KIB,...extra};
  return {commands,exec,options};
}

test('macOS retains Xcode and pressure observations',()=>{
  const e=environment('darwin','arm64','arm64','arm64-apple-macosx27.0');
  const host=hostSnapshot(e.exec,e.options);
  assert.equal(host.xcode,'Xcode 27.2');
  assert.equal(host.memory_pressure_source,'memory_pressure');
  assert.equal(host.machine_architecture,'arm64');
});
for(const [architecture,machine] of [['x64','x86_64'],['arm64','aarch64']]) {
  test('Ubuntu '+machine+' avoids Darwin probes',()=>{
    const e=environment('linux',architecture,machine,machine+'-unknown-linux-gnu');
    const host=hostSnapshot(e.exec,e.options);
    assert.equal(host.xcode,null);
    assert.equal(host.xcode_not_applicable,true);
    assert.equal(host.memory_pressure_source,'/proc/pressure/memory');
    assert.ok(!e.commands.some(c=>['sw_vers','xcodebuild','memory_pressure','sysctl'].includes(c)));
  });
}
test('missing Linux pressure is explicit, never a fake observation',()=>{
  const e=environment('linux','x64','x86_64','x86_64-unknown-linux-gnu',{
    read:p=>{if(p==='/etc/os-release') return 'ID=ubuntu\nVERSION_ID=24.04';
      throw Object.assign(Error('missing'),{code:'ENOENT'});}
  });
  assert.equal(hostSnapshot(e.exec,e.options).memory_pressure,null);
});
test('rejects unsupported distro, target and architecture',()=>{
  const distro=environment('linux','x64','x86_64','x86_64-unknown-linux-gnu',{read:()=> 'ID=debian\nVERSION_ID=12'});
  assert.throws(()=>hostSnapshot(distro.exec,distro.options),/Ubuntu/);
  const target=environment('linux','arm64','aarch64','x86_64-unknown-linux-gnu');
  assert.throws(()=>hostSnapshot(target.exec,target.options),/target/);
  const arch=environment('linux','x64','aarch64','aarch64-unknown-linux-gnu');
  assert.throws(()=>hostSnapshot(arch.exec,arch.options),/architecture/);
  assert.throws(()=>osRelease('ID=ubuntu\nID=debian'),/Duplicate/);
});
test('minimum capacity across monitored filesystems and fail closed',()=>{
  const stat=p=>({bavail:p==='a'?5n:3n,bsize:4096n});
  assert.equal(availableKiB(['a','b'],stat),12);
  assert.throws(()=>availableKiB(['a'],()=>({bavail:-1n,bsize:4096n})));
  assert.throws(()=>availableKiB(['a'],()=>{throw Error('stat failed');}));
  assert.equal(ENTRY_KIB,16777216);
  assert.equal(GUARD_KIB,4194304);
});
test('process inventory matches executable names, not shell arguments',()=>{
  assert.deepEqual(activeSwiftProcesses('  1 /usr/bin/swift\n 2 swift-frontend\n 3 /bin/bash\n 4 node'),[
    {pid:1,command:'swift'},{pid:2,command:'swift-frontend'}]);
  assert.throws(()=>activeSwiftProcesses('unexpected'));
});
