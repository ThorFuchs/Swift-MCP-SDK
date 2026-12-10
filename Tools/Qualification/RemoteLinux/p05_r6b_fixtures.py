#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""R6-B: locked external fixture preparation; separate scoped native replay on R5."""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys

ROOT = Path('/workspaces')
SDK = ROOT / 'rc1-p05-source-r1'
SCRATCH = ROOT / 'rc1-p05-native-003/scratch'
CACHE = ROOT / 'rc1-p05-native-003/cache'
BASE = '96cde36b1651e0205c260b6ac3cde08ec195bff4'
TREE = 'fd0b0cf04cc1499b99aba378425ce809550ea389'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
AUDIT = 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS'
GIB = 1024**3
HELPERS = {'rc1_diagnostic.py': 'ea792924b1c690c382795470fc9c9f7f7efdded3',
           'qualification_support.py': '21ae112630b5e62d041b0c65a3f556742c32d3fb',
           'run_loopback_bearer_warm.py': '32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a',
           'run_integrated_checkpoint.py': 'ddf633d346a6bbe2e69dda60cdb46515b83e6f95',
           'p05_multitarget.py': '3f51128ddfcc27d4ee3b2f52633efe98145d3a7e'}
TERMINAL = {'summary.json': '13a11c970f801a2a0e5ed84105c5eb0c6e9e2e0a859a5effb175f38cd047effa',
            'preflight.json': '416f095c35a8d8ecacea48e050446e5c0cc8e26941c38f60dcf9f18465748d91',
            'debug-discovery.stdout': 'f0b21c4b9b1295933a9ef47f72d186416e3c470dc94a7afdb55d0d19efac8e2c',
            'debug-full.json': '8e10b54c8e91ab4fe8c02a40893edfd2a932d6e3670633daf77e64f576118ae8',
            'debug-full.stdout': 'a2c7a8ab12c02997411cfe5e4978845a4e0587632cbd9d9df486b4d9214bc4bd',
            'debug-full.stderr': 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'}
DRIVER007 = 'f1fede295fcb1a3a1ae232e063c3bb9918143fb1c6116af13df3c06a7b573ecc'
# label, relative package directory, product, required environment key, historical lock blob
PACKAGES = (
    ('fixture', 'Tools/StdioFixture', 'StdioFixture', 'MCP_STDIO_FIXTURE', 'd901cc83927af33ca876e57b791539b2c5dc132b'),
    ('example', 'Examples/StdioServer', 'ExampleStdioServer', 'MCP_EXAMPLE_STDIO', '82de1f545b70c780b4c66aa9ea301d35243f3fdc'),
)
SUBSET = set('swift-asn1 swift-async-algorithms swift-collections swift-crypto swift-distributed-tracing swift-json swift-log swift-metrics swift-service-context swift-service-lifecycle swift-sqlite swift-subprocess swift-system'.split())
CHANGES = {'swift-async-algorithms': ('1.1.7', '1.1.5'), 'swift-collections': ('1.7.5', '1.6.0')}
GROUPS = {
    'server-stdio': '''fragmentedCoalescedExactIDsAndProtocolOnlyStdout
recognizableNotificationsSilentAndD01Preserved
cancellationBypassesSaturatedWorkersAndContinues
actualSubscriptionServerEOFUsesD02AndProgress
clientSubscriptionCancellationHasNoTerminalFrame
malformedFramingPoisonsOnlyOwnedChild
stalledOutputIsFiniteAndNeverAppendsSecondFrame
largeSuccessfulFrameSurvivesRealPipeBackpressure
brokenOutputSurvivesDefaultSIGPIPE
EOFDeadlineCancelsAndJoinsProvider
queuedCancellationUsesExactIDsAndUnknownIDsDoNotPoisonReuse
concurrentResponsesRemainWholeAndFinishOutOfOrder
ingressAndOutputOverflowReleaseAllAccounting
boundedProviderResultLeavesRealStdioChildUsable
idleReadDeadlineAndRepeatedSubprocessCleanup'''.splitlines(),
    'client-stdio': '''listenOverStdioAcknowledgesAndCancelsCleanly
pendingRequestLimitAndOversizedMessagesFailClosed
aTransportCanBeRunAgainAfterTheServerExited
concurrentRequestsProgressAndShutdownOverOneChannel
cancellingACallNotifiesTheServerAndKeepsTheChannelUsable'''.splitlines(),
    'client-lifecycle': '''abnormalExitFailsActiveProviderAndListenWithoutGracefulTerminal
receiverFailureReleasesRealSubscriptionAndRecovers
hostRunCancellationJoinsChildAndEndsIndependentExchange
sameTransportReusesRetiredExactIdentityOnlyAfterAbnormalRunJoins
realProviderCancellationExitsWhileChannelRemainsOpen
clientListenCancellationReleasesHubBeforeProcessShutdown
realServerEOFClosesListenWithExactCancellationAndTerminal'''.splitlines(),
    'standalone-example': ['realStdioExampleFragmentsErrorsSilenceCancellationAndBackpressure', 'standaloneStdioSignalCancelsOwnedProviderAndJoins'],
}
EXPECTED = dict.fromkeys((n for names in GROUPS.values() for n in names), 1)
EXPECTED['malformedFramingPoisonsOnlyOwnedChild'] = 6
DURATION = r'[0-9]+(?:\.[0-9]+)? seconds?'
START = '◇ Test run started.'
END = re.compile(r'✔ Test run with ([0-9]+) tests?(?: in [0-9]+ suites?)? passed after ' + DURATION + r'\.')
PASS = re.compile(r'✔ Test (?!run with )(.+) passed after ' + DURATION + r'\.')


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def plain_file(path):
    require(path.is_file() and not path.is_symlink() and path.resolve() == path, 'not a canonical regular file: ' + str(path))
    return path


def sha(path):
    h = hashlib.sha256()
    with plain_file(path).open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def blob(path):
    data = plain_file(path).read_bytes()
    return hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()


def read_json(path):
    def unique(pairs):
        d = {}
        for k, v in pairs:
            require(k not in d, 'duplicate JSON key: ' + k)
            d[k] = v
        return d
    return json.loads(plain_file(path).read_text(encoding='utf-8'), object_pairs_hook=unique)


def write_json(path, value):
    with path.open('x', encoding='utf-8') as f:
        f.write(json.dumps(value, indent=2, ensure_ascii=False) + '\n')


def pins(lock, count):
    rows = lock['pins']
    out = {p['identity']: p for p in rows}
    require(lock['version'] == 3 and len(rows) == len(out) == count, 'unexpected pin inventory')
    for key, p in out.items():
        require(p['kind'] == 'remoteSourceControl' and set(p['state']) == {'version', 'revision'} and
                p['location'].startswith('https://') and p['state']['version'] and
                re.fullmatch('[0-9a-f]{40}', p['state']['revision']), 'invalid pin: ' + key)
    return out


def derive(root_lock, fixture_lock):
    root, old = pins(root_lock, 27), pins(fixture_lock, 13)
    require(set(old) == SUBSET and SUBSET <= set(root), 'unexpected fixture subset')
    require(all((p['location'], p['kind']) == (root[k]['location'], root[k]['kind']) for k, p in old.items()), 'fixture source mismatch')
    changed = {k for k in old if old[k] != root[k]}
    require(changed == set(CHANGES), 'unexpected fixture pin delta')
    require(all((old[k]['state']['version'], root[k]['state']['version']) == pair for k, pair in CHANGES.items()), 'wrong fixture version delta')
    return {**fixture_lock, 'pins': [copy.deepcopy(root[p['identity']]) for p in fixture_lock['pins']]}


def classify(log, expected):
    runs, issues, marks, current = [], [], [], None
    for line in log.splitlines():
        if line.startswith(('✘ ', '↷ ')) or (line.startswith(('✔ ', '◇ ')) and re.search(r'\b(?:known issues?|was cancelled|skipped)\b', line)):
            issues.append(line)
        if re.search(r'^Test Case .* (?:failed|skipped)\b', line) or re.search(r'Executed \d+ tests?, with [1-9]\d* failures?', line):
            issues.append(line)
        if line == START:
            if current is not None:
                issues.append('nested or unclosed run')
            current = []
        elif (end := END.fullmatch(line)):
            if current is None:
                issues.append('terminal without start')
            else:
                count = int(end.group(1))
                runs.append({'reported': count, 'observed': len(current)})
                if count != len(current):
                    issues.append('per-run count mismatch')
                current = None
        elif PASS.fullmatch(line):
            marks.append(line)
            if current is None:
                issues.append('pass outside run')
            else:
                current.append(line)
    if current is not None or not runs:
        issues.append('missing completed run')
    named = {}
    for name, count in expected.items():
        suffix = f' with {count} test cases' if count > 1 else ''
        pattern = re.compile(r'✔ Test ' + re.escape(name) + r'\([^)]*\)' + suffix + r' passed after ' + DURATION + r'\.')
        hits = [line for line in marks if pattern.fullmatch(line)]
        all_hits = [line for line in marks if line.startswith('✔ Test ' + name + '(')]
        named[name] = hits[0] if len(hits) == len(all_hits) == 1 else None
    total = sum(g['reported'] for g in runs)
    clean = not issues and len(marks) == total == len(expected) and all(named.values())
    return {'clean': clean, 'total_functions': total, 'minimum_cases': sum(expected.values()), 'runs': runs, 'problems': issues, 'named_pass_lines': named}


def smoke_ok(label, stdout, stderr):
    lines = stderr.splitlines()
    if label == 'fixture':
        required = ('READY', 'CLEAN frames=0 writer=0 active=0 requests=0 buffered=0 events=0')
    else:
        required = ('EXAMPLE_READY stdio', 'EXAMPLE_STOPPED joined=1 active=0')
    return stdout == '' and all(lines.count(x) == 1 for x in required) and lines.index(required[0]) < lines.index(required[1]) and not any(x.startswith(('FAIL ', 'STOP ', 'EXAMPLE_FAILED')) for x in lines)


def self_test():
    require(len(EXPECTED) == 29 and sum(EXPECTED.values()) == 34, 'fixture inventory mismatch')
    controls = 1
    def check(ok):
        nonlocal controls
        require(ok, 'self-test failed')
        controls += 1
    def rejected(fn):
        try:
            fn()
        except RuntimeError:
            check(True)
        else:
            raise RuntimeError('negative self-test accepted')
    def pin(k, v):
        return {'identity': k, 'kind': 'remoteSourceControl', 'location': 'https://example.invalid/' + k, 'state': {'version': v, 'revision': 'a'*40}}
    old = {'version': 3, 'originHash': 'fixture', 'pins': [pin(k, CHANGES.get(k, ('1.0.0',))[0]) for k in sorted(SUBSET)]}
    root = {'version': 3, 'pins': [pin(k, CHANGES.get(k, ('1.0.0', '1.0.0'))[1]) for k in sorted(SUBSET)] + [pin('extra'+str(i), '1.0.0') for i in range(14)]}
    good = derive(root, old)
    check(set(pins(good, 13)) == SUBSET and all(p == pins(root, 27)[k] for k, p in pins(good, 13).items()) and good['originHash'] == 'fixture')
    for bad in (dict(old, pins=old['pins'][:-1]), dict(old, pins=old['pins'][:-1]+[old['pins'][0]]), dict(old, version=2)):
        rejected(lambda bad=bad: derive(root, bad))
    bad = copy.deepcopy(old); bad['pins'][0]['location'] += '-fork'
    rejected(lambda: derive(root, bad))
    bad = copy.deepcopy(old); bad['pins'][0]['state']['revision'] = 'b'*40
    rejected(lambda: derive(root, bad))
    expected = {'a': 1, 'b': 6}
    a = '✔ Test a() passed after 0.1 seconds.'
    b = '✔ Test b(_:) with 6 test cases passed after 0.2 seconds.'
    end = '✔ Test run with 1 test in 1 suite passed after 1 second.'
    log = '\n'.join((START, a, end, START, b, end))
    check(classify(log, expected)['clean'])
    for bad in (log.replace('6 test cases','5 test cases'),log.replace(b,''),log.replace(a,a+'\n'+a),log+'\n✘ Test c() failed',log+'\n↷ Test c() skipped',log+'\n'+START,log+'\n'+end,log.replace(end,'✔ Test run with 2 tests passed after 1 second.',1),log.replace(a,a.replace('a()','c()'))):
        check(not classify(bad, expected)['clean'])
    for label, good in (('fixture','READY\nCLEAN frames=0 writer=0 active=0 requests=0 buffered=0 events=0\n'),('example','EXAMPLE_READY stdio\nEXAMPLE_STOPPED joined=1 active=0\n')):
        check(smoke_ok(label,'',good))
        check(not smoke_ok(label,'unexpected',good))
        check(not smoke_ok(label,'',good.splitlines()[0]))
    print(f'P05_R6B_CONTROLS={controls} PASS')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--phase', choices=('prepare','replay'), default='prepare')
    parser.add_argument('--configuration', choices=('debug','release'), default='debug')
    parser.add_argument('--attempt', type=int, default=1)
    parser.add_argument('--prepared-attempt', type=int, default=1)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--host-window-confirmed', action='store_true')
    parser.add_argument('--reuse-root-scratch', action='store_true')
    parser.add_argument('--self-test', action='store_true')
    a = parser.parse_args()
    require(1 <= a.attempt <= 99 and 1 <= a.prepared_attempt <= 99, 'invalid attempt')
    require(not a.execute or (a.host_window_confirmed and not a.self_test and (a.phase == 'prepare' or a.reuse_root_scratch)), 'explicit execution/host/scratch consent required')
    require(a.phase != 'prepare' or not a.reuse_root_scratch, 'prepare never uses root scratch for writes')
    self_test()
    if a.self_test:
        return 0
    here = Path(__file__).resolve().parent
    for name, expected in HELPERS.items():
        require(blob(here/name) == expected, 'helper blob mismatch: '+name)
    import rc1_diagnostic as r
    import run_integrated_checkpoint as c
    from run_loopback_bearer_warm import inventory, verified_receipt
    from qualification_support import workspace_checkouts
    import p05_multitarget as multi
    host = c.host_probe('x86_64')
    require(not host['reasons'] and r.GUARD == 4*GIB, 'host/toolchain/live guard mismatch')
    r.SDK, r.TREE, r.LOCK = BASE, TREE, LOCK
    env = {'PATH':os.environ['PATH'],'HOME':os.environ['HOME'],'LANG':'C.UTF-8','LC_ALL':'C.UTF-8','GIT_TERMINAL_PROMPT':'0','GIT_OPTIONAL_LOCKS':'0','GIT_CONFIG_GLOBAL':'/dev/null','GIT_CONFIG_NOSYSTEM':'1'}
    mode = a.configuration
    out = ROOT/f'rc1-p05-r6b-{mode}-{a.phase}-{a.attempt:03d}'
    prep = out if a.phase == 'prepare' else ROOT/f'rc1-p05-r6b-{mode}-prepare-{a.prepared_attempt:03d}'
    staged = prep/'rc1-p05-r6b-sdk'
    require(all(p.is_dir() and p.resolve(strict=True)==p for p in (ROOT, SDK, SCRATCH, CACHE)), 'unexpected canonical paths')
    require(not out.exists() and not out.is_symlink(), 'fresh output required')
    require(len({p.stat().st_dev for p in (ROOT,SDK,SCRATCH,CACHE)})==1, 'build volume mismatch')
    require(min(r.free(Path('/')),r.free(ROOT),r.free(SDK)) >= 16*GIB, '16 GiB entry guard')
    def git(path,*args): return r.git(path,*args,env=env)
    def detached(path):
        require(subprocess.run(['git','-C',str(path),'symbolic-ref','-q','HEAD'],env=env,capture_output=True,timeout=30).returncode == 1,'source not detached')
    def no_config(path):
        require(not any((path/'.swiftpm/configuration'/n).exists() for n in ('mirrors.json','registries.json')), 'unreviewed resolver config')
    def root_exact():
        r.exact_source(SDK,env); detached(SDK); no_config(SDK)
    root_exact()
    root_lock=read_json(SDK/'Package.resolved')
    expected_root=pins(root_lock,27)
    def snapshot():
        runs={str(n):inventory(r,ROOT/f'rc1-p05-native-{n:03d}') for n in range(3,8)}
        drivers={str(n):sha(ROOT/f'rc1-p05-native-{n:03d}.driver.log') for n in range(3,8)}
        return {'runs':runs,'drivers':drivers}
    history=snapshot(); run7=ROOT/'rc1-p05-native-007'
    require(all(history['runs']['7'].get(k)==v for k,v in TERMINAL.items()) and history['drivers']['7']==DRIVER007,'operator terminal digest mismatch')
    p=read_json(run7/'preflight.json'); summary=read_json(run7/'summary.json')
    require((summary['status'],summary['sdk'],summary['tree'],summary['lock'],summary['error'],summary['prior_receipts_unchanged'])==('HOLD',BASE,TREE,LOCK,'debug-full did not complete successfully',True),'Run 007 summary mismatch')
    expected_stages = {'preserve-source':{'exit':0},'checkout':{'exit':0},'graph-before':{'exit':0,'audit':AUDIT},'debug-build':{'exit':0},'debug-mrtr':{'exit':0,'classification':'NAMED_WITNESSES_MATCH_PENDING_REVIEW'},'debug-discovery':{'exit':0},'debug-focus':{'exit':0,'classification':'NAMED_WITNESSES_MATCH_PENDING_REVIEW'},'debug-full':{'exit':1}}
    require(summary['stages']==expected_stages,'Run 007 stage inventory mismatch')
    require(p['historical_receipts_by_run']=={k:v for k,v in history['runs'].items() if k!='7'} and p['historical_driver_sha256_by_run']=={k:v for k,v in history['drivers'].items() if k!='7'},'Run 007 historical links mismatch')
    require((p['sdk'],p['tree'],p['lock'],p['scratch'],p['cache'],p['cache_bytes_mutable'])==(BASE,TREE,LOCK,str(SCRATCH),str(CACHE),True),'Run 007 preflight identity mismatch')
    def common(package,scratch,cache): return ['--package-path',str(package),'--scratch-path',str(scratch),'--cache-path',str(cache)]
    root_common=common(SDK,SCRATCH,CACHE)
    def graph_cmd(args): return ['swift','package',*args,'--disable-automatic-resolution','show-dependencies','--format','json']
    old_test=['swift','test',*root_common,'--disable-automatic-resolution','--jobs','2','-c','debug','--no-parallel','--skip-build']
    verified_receipt(r,run7,'debug-full',old_test,1)
    verified_receipt(r,run7,'graph-before',graph_cmd(root_common),0)
    verified_receipt(r,run7,'debug-focus',old_test+['--filter','|'.join(c.FOCUS)],0)
    verified_receipt(r,run7,'debug-discovery',['swift','test',*root_common,'--disable-automatic-resolution','--jobs','2','-c','debug','list','--skip-build'],0)
    focus=multi.classify((run7/'debug-focus.stdout').read_text(errors='replace')+'\n'+(run7/'debug-focus.stderr').read_text(errors='replace'),c.FOCUS,True)
    require(focus['clean'] and focus==read_json(run7/'debug-focus.classification.json'),'Run 007 focus evidence mismatch')
    require(r.audit(SDK,SCRATCH,run7/'graph-before.stdout',env)==AUDIT,'root graph mismatch')
    derived={}
    for label,rel,product,key,old_blob in PACKAGES:
        path=SDK/rel/'Package.resolved'
        require(blob(path)==old_blob,'historical fixture lock blob mismatch')
        derived[label]=derive(root_lock,read_json(path))
    lock_paths={rel+'/Package.resolved' for _,rel,_,_,_ in PACKAGES}
    def staged_exact(lock_hashes):
        require(staged.is_dir() and staged.resolve(strict=True)==staged,'staged SDK path mismatch')
        require(git(staged,'rev-parse','HEAD')==BASE and git(staged,'rev-parse','HEAD^{tree}')==TREE and sha(staged/'Package.resolved')==LOCK,'staged source identity mismatch')
        detached(staged); no_config(staged)
        require(set(git(staged,'diff','--name-only','HEAD').splitlines())==lock_paths and not git(staged,'ls-files','--others','--exclude-standard'),'unexpected staged source delta')
        for label,rel,_,_,_ in PACKAGES:
            package=staged/rel; no_config(package)
            require(pins(read_json(package/'Package.resolved'),13)==pins(derived[label],13),'fixture lock pin drift: '+label)
            if label in lock_hashes:
                require(sha(package/'Package.resolved')==lock_hashes[label],'fixture lock bytes changed: '+label)
    def audit_external(label,rel,graph_path):
        package=staged/rel; scratch=prep/label/'scratch'
        expected=pins(derived[label],13); identity=staged.name.lower()
        require(identity not in expected,'local identity collision')
        def local(node,field):
            require(node['identity']==identity and node['name']=='Swift-MCP-SDK' and Path(node[field]).is_absolute() and Path(node[field]).resolve(strict=True)==staged,'local SDK path/name/identity mismatch')
        graph=read_json(graph_path); pending=list(graph['dependencies']); seen={}; local_count=0
        while pending:
            node=pending.pop(); k=node['identity']
            if k==identity:
                local(node,'url'); local_count+=1
            else:
                value=(r.normalized(node['url']),node['version'])
                require(k in expected and value==(r.normalized(expected[k]['location']),expected[k]['state']['version']) and (k not in seen or seen[k]==value),'unexpected graph pin: '+k)
                seen[k]=value
            pending.extend(node['dependencies'])
        require(local_count>0 and set(seen)==set(expected),'fixture graph inventory mismatch')
        state=read_json(scratch/'workspace-state.json'); remote=[]; locals_=[]
        for dep in state['object']['dependencies']:
            ref=dep['packageRef']
            if ref['kind']=='remoteSourceControl': remote.append(dep)
            else:
                require(ref['kind']=='fileSystem','unexpected workspace dependency kind'); local(ref,'location'); locals_.append(dep)
        require(len(locals_)==1,'local workspace inventory mismatch')
        filtered={**state,'object':{**state['object'],'dependencies':remote}}
        checkouts=workspace_checkouts(expected,filtered,scratch/'checkouts')
        for k,path in checkouts.items():
            require(git(path,'rev-parse','HEAD')==expected[k]['state']['revision'] and not git(path,'status','--porcelain','--untracked-files=all'),'fixture checkout revision/cleanliness mismatch: '+k)
        return len(checkouts)
    def package_commands(label,rel,product):
        args=common(staged/rel,prep/label/'scratch',prep/'cache')
        build=['swift','build',*args,'--disable-automatic-resolution','--jobs','2','-c',mode]
        return {'resolve':['swift','package',*args,'--force-resolved-versions','resolve'], 'graph-before':graph_cmd(args),'build':build+['--product',product],'bin-path':build+['--show-bin-path'],'graph-after':graph_cmd(args)}
    def binary(label,product):
        path=Path((prep/label/'bin-path.stdout').read_text().strip())/product
        require(path.is_absolute() and (prep/label/'scratch') in path.parents and os.access(plain_file(path),os.X_OK),'invalid fixture executable path')
        with path.open('rb') as f: header=f.read(20)
        require(header[:6]==b'\x7fELF\x02\x01' and header[18:20]==b'\x3e\x00','not an ELF64 x86_64 executable')
        return path
    def smoke_command(path): return ['/bin/bash','-c','exec "$1" </dev/null','fixture-smoke',str(path)]
    def prepared_receipts():
        return {'top':inventory(r,prep),'packages':{label:inventory(r,prep/label) for label,*_ in PACKAGES}}
    def verify_prepared():
        s=read_json(prep/'summary.json')
        require((s['status'],s['sdk'],s['tree'],s['lock'],s['configuration'],s['history'])==('FIXTURES_READY_PENDING_REVIEW',BASE,TREE,LOCK,mode,history),'prepared summary identity mismatch')
        require(s['phase']=='prepare' and s['historical_receipts_unchanged'] is True,'prepared integrity mismatch')
        require(set(s['artifacts'])=={label for label,*_ in PACKAGES},'prepared artifact inventory mismatch')
        staged_exact({k:v['lock_sha256'] for k,v in s['artifacts'].items()})
        bindings={}
        for label,rel,product,key,old_blob in PACKAGES:
            row=s['artifacts'][label]; directory=prep/label
            require(blob(directory/'original.Package.resolved')==old_blob and read_json(directory/'derived.Package.resolved')==derived[label] and sha(directory/'resolved.Package.resolved')==row['lock_sha256'],'prepared lock evidence mismatch: '+label)
            for name,command in package_commands(label,rel,product).items(): verified_receipt(r,directory,name,command,0)
            path=binary(label,product)
            require(row=={'path':str(path),'sha256':sha(path),'lock_sha256':sha(staged/rel/'Package.resolved'),'graph_pins':13},'prepared artifact mismatch: '+label)
            verified_receipt(r,directory,'smoke',smoke_command(path),0)
            require(smoke_ok(label,(directory/'smoke.stdout').read_text(),(directory/'smoke.stderr').read_text()),'smoke evidence mismatch')
            require(audit_external(label,rel,directory/'graph-before.stdout')==audit_external(label,rel,directory/'graph-after.stdout')==13,'prepared graph mismatch')
            bindings[key]=str(path)
        return bindings,s['artifacts']
    if a.phase=='replay':
        bindings,artifacts=verify_prepared(); prep_snapshot=prepared_receipts()
    preflight={'status':'READY_TO_ATTEMPT_NOT_QUALIFIED','phase':a.phase,'sdk':BASE,'tree':TREE,'lock':LOCK,'configuration':mode,'host':host,'out':str(out),'prepared':str(prep),'history':history,'root_scratch_mutable':a.phase=='replay','build_free_bytes':r.free(ROOT),'expected_functions':29,'minimum_cases':34,'network_isolated':False}
    if a.phase=='replay':
        preflight['bindings']=bindings; preflight['prepared_receipts']=prep_snapshot; preflight['artifacts']=artifacts
    print(json.dumps(preflight,indent=2))
    if not a.execute: return 0
    r.enable_subreaper()
    for sig in (signal.SIGTERM,signal.SIGINT,signal.SIGHUP): signal.signal(sig,r.note_signal)
    os.umask(0o077); out.mkdir(mode=0o700)
    for name in ('home','tmp','cache'): (out/name).mkdir()
    env.update(HOME=str(out/'home'),TMPDIR=str(out/'tmp'),XDG_CACHE_HOME=str(out/'cache'))
    os.chdir(out); write_json(out/'preflight.json',preflight)
    result={'status':'HOLD','sdk':BASE,'tree':TREE,'lock':LOCK,'configuration':mode,'phase':a.phase,'history':history,'artifacts':{},'stages':{}}
    def stage(directory,name,command,limit,extra=None):
        root_exact()
        code=r.run_owned(command,name,limit,SDK,directory,env if extra is None else {**env,**extra})
        result['stages'][str(directory.relative_to(out))+'/'+name]={'exit':code}
        root_exact()
        return code
    def run(directory,name,command,limit,extra=None):
        require(stage(directory,name,command,limit,extra)==0,'stage failed: '+name)
        verified_receipt(r,directory,name,command,0)
    try:
        if a.phase=='prepare':
            run(out,'stage-source',['git','-c','core.hooksPath=/dev/null','-C',str(SDK),'worktree','add','--detach',str(staged),BASE],120)
            r.exact_source(staged,env); detached(staged)
            lock_hashes={}
            for label,rel,_,_,old_blob in PACKAGES:
                directory=out/label; directory.mkdir(); (directory/'scratch').mkdir()
                path=staged/rel/'Package.resolved'
                require(blob(path)==old_blob,'staged original lock mismatch')
                (directory/'original.Package.resolved').write_bytes(path.read_bytes())
                write_json(directory/'derived.Package.resolved',derived[label])
                path.write_bytes((directory/'derived.Package.resolved').read_bytes())
                lock_hashes[label]=sha(path)
            staged_exact(lock_hashes)
            for label,rel,product,key,_ in PACKAGES:
                directory=out/label; path=staged/rel/'Package.resolved'; cmds=package_commands(label,rel,product)
                staged_exact(lock_hashes)
                code=stage(directory,'resolve',cmds['resolve'],1200)
                (directory/'resolved.Package.resolved').write_bytes(plain_file(path).read_bytes())
                require(code==0,'locked-only fixture resolution failed: '+label); verified_receipt(r,directory,'resolve',cmds['resolve'],0)
                require(pins(read_json(path),13)==pins(derived[label],13),'locked resolution changed pins')
                lock_hashes[label]=sha(path); staged_exact(lock_hashes)
                for name,limit in (('graph-before',300),('build',5400),('bin-path',300)):
                    run(directory,name,cmds[name],limit); staged_exact(lock_hashes)
                    if name=='graph-before': require(audit_external(label,rel,directory/'graph-before.stdout')==13,'pre-build graph mismatch')
                exe=binary(label,product); binary_hash=sha(exe)
                run(directory,'smoke',smoke_command(exe),300)
                require(smoke_ok(label,(directory/'smoke.stdout').read_text(),(directory/'smoke.stderr').read_text()) and sha(exe)==binary_hash,'EOF smoke failed: '+label)
                run(directory,'graph-after',cmds['graph-after'],300); staged_exact(lock_hashes)
                require(audit_external(label,rel,directory/'graph-after.stdout')==13 and sha(exe)==binary_hash,'post-build identity mismatch')
                result['artifacts'][label]={'path':str(exe),'sha256':binary_hash,'lock_sha256':lock_hashes[label],'graph_pins':13}
            result['status']='FIXTURES_READY_PENDING_REVIEW'
        else:
            require(verify_prepared()==(bindings,artifacts) and prepared_receipts()==prep_snapshot,'prepared evidence changed after preflight')
            result['artifacts']=artifacts; result['bindings']=bindings
            run(out,'root-graph-before',graph_cmd(root_common),300)
            require(r.audit(SDK,SCRATCH,out/'root-graph-before.stdout',env)==AUDIT,'replay pre-graph mismatch')
            tests=['swift','test',*root_common,'--disable-automatic-resolution','--jobs','2','-c',mode,'--no-parallel']
            # Warm build on exact R5; never assume old test binaries are current.
            # Capture each group independently even if another group fails.
            all_clean=True
            for group,names in GROUPS.items():
                current={n:EXPECTED[n] for n in names}; cmd=tests+['--filter','|'.join(names)]
                code=stage(out,group,cmd,5400,bindings)
                classification=classify((out/(group+'.stdout')).read_text(errors='replace')+'\n'+(out/(group+'.stderr')).read_text(errors='replace'),current)
                write_json(out/(group+'.classification.json'),classification)
                receipt=read_json(out/(group+'.json'))
                require(receipt['reason']=='completed' and receipt['cleanup']=='JOINED' and receipt['error_type'] is None,'replay process/guard failure')
                verified_receipt(r,out,group,cmd,code)
                all_clean=all_clean and code==0 and classification['clean']
                require(verify_prepared()==(bindings,artifacts) and prepared_receipts()==prep_snapshot,'fixture identity/evidence changed during replay')
            run(out,'root-graph-after',graph_cmd(root_common),300)
            require(r.audit(SDK,SCRATCH,out/'root-graph-after.stdout',env)==AUDIT,'replay post-graph mismatch')
            require(all_clean,'one or more fixture groups failed or lack evidence')
            result['status']='FIXTURE_SCOPE_PASS_PENDING_REVIEW'
    except (RuntimeError,ValueError,TypeError,KeyError,OSError,subprocess.SubprocessError) as error:
        result['error']=str(error)
    finally:
        try:
            root_exact(); result['historical_receipts_unchanged']=snapshot()==history
            if a.phase=='replay':
                result['prepared_receipts_unchanged']=prepared_receipts()==prep_snapshot and verify_prepared()==(bindings,artifacts)
                if not result['prepared_receipts_unchanged']: result['status']='INTEGRITY_FAIL'
        except (RuntimeError,ValueError,TypeError,KeyError,OSError,subprocess.SubprocessError) as error:
            result['historical_receipts_unchanged']=False; result['integrity_error']=str(error)
        if not result['historical_receipts_unchanged']: result['status']='INTEGRITY_FAIL'
        write_json(out/'summary.json',result); print(json.dumps(result,indent=2))
    return 0 if result['status'] in ('FIXTURES_READY_PENDING_REVIEW','FIXTURE_SCOPE_PASS_PENDING_REVIEW') else 1


if __name__=='__main__':
    try: sys.exit(main())
    except (RuntimeError,ValueError,TypeError,KeyError,OSError,subprocess.SubprocessError) as error:
        print('HOLD:',type(error).__name__,str(error),file=sys.stderr); sys.exit(1)
