#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""R6B-R4: read-only Run004 fixture recovery, warm Debug root build and 29/34 gate.

Never rerun or overwrite Run004. Its fixture build receipts exist; their binary
hashes were not persisted before interruption. Bind current bytes explicitly.
The only mutable prior build area is the already-authorized Run003 root
scratch/cache. Recheck source, graph, receipts, and resources before execution.
"""
import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile

import run_fixture_r6b as q
import rc1_diagnostic as r
import run_integrated_checkpoint as c
import run_integrated_checkpoint_warm_r5 as r5
import p05_fixture_classifier as fc
from run_loopback_bearer_warm import inventory

HERE = Path(__file__).resolve().parent
ARCHIVE = q.ROOT / 'rc1-p05-fixture-r6b-004'
OUT = q.ROOT / 'rc1-p05-fixture-r6b-005'
ROOT_SCRATCH = q.RUNS[3] / 'scratch'
ROOT_CACHE = q.RUNS[3] / 'cache'
Q_BLOB = '4fc4de7840cef82015fc42926180c6b161d45d7b'
WARM_ENTRY = 10 * 1024**3
SCHEMA = 'ef70b61f99b6d2e5e3b46863822eab08dff6a45bedc7a08914e0e5b133f40203'
TARGETS = ('MCPStdioTests', 'MCPClientTests', 'MCPClientStdioLifecycleTests',
           'MCPServerTestingTests')
SUCCESS = 'R6B_WARM_DEBUG_FIXTURE_GATES_PENDING_INDEPENDENT_REVIEW'


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def regular(path):
    require(path.is_file() and not path.is_symlink() and
            path.resolve(strict=True) == path, 'not a canonical regular file: ' + str(path))
    return q.sha256(path)


def receipt(run, stage, command):
    p = run / (stage + '.json')
    regular(p)
    rec = q.read_json(p)
    require(rec['stage'] == stage and rec['command'] == command and
            rec['exit'] == 0 and rec['reason'] == 'completed' and
            rec['cleanup'] == 'JOINED' and rec['error_type'] is None,
            'invalid completed receipt: ' + stage)
    for stream in ('stdout', 'stderr'):
        require(regular(run / (stage + '.' + stream)) == rec[stream + '_sha256'],
                'receipt output mismatch: ' + stage + '.' + stream)
    return rec


def common(package, scratch, cache):
    return ['--package-path', str(package), '--scratch-path', str(scratch),
            '--cache-path', str(cache), '--disable-automatic-resolution']


def bin_from_path(text, scratch, executable):
    lines = text.strip().splitlines()
    require(len(lines) == 1 and Path(lines[0]).is_absolute(), 'invalid bin-path response')
    product = Path(lines[0])
    binary = product / executable
    require(product.is_dir() and product.resolve(strict=True) == product and
            binary.is_relative_to(scratch) and os.access(binary, os.X_OK),
            'executable outside admitted scratch or nonexecutable')
    return binary, regular(binary)


def product_resources(product):
    # Resources are adjacent to the native SwiftPM product. Hash actual bytes,
    # including the bundled frozen schema, without fabricating a resource bundle.
    rows = {}
    for bundle in sorted(product.iterdir()):
        if bundle.name.endswith(('.resources', '.bundle')):
            require(bundle.is_dir() and not bundle.is_symlink() and
                    bundle.resolve(strict=True) == bundle, 'noncanonical resource bundle')
            for item in sorted(bundle.rglob('*')):
                require(not item.is_symlink(), 'resource symlink: ' + str(item))
                if item.is_file():
                    rows[str(item)] = regular(item)
                else:
                    require(item.is_dir(), 'unexpected resource entry')
    require(any(Path(p).name == 'schema.json' and h == SCHEMA for p, h in rows.items()),
            'actual frozen schema resource missing or invalid: ' + str(product))
    return rows


def preflight_history(env):
    r.SDK, r.TREE, r.LOCK = q.SDK_HEAD, q.SDK_TREE, q.LOCK
    r.exact_source(q.SDK, env)
    require(r.git(q.OLD_SDK, 'rev-parse', 'HEAD', env=env) == q.OLD_HEAD and
            r.git(q.OLD_SDK, 'rev-parse', 'HEAD^{tree}', env=env) == q.OLD_TREE and
            not r.git(q.OLD_SDK, 'status', '--porcelain', '--untracked-files=all', env=env) and
            regular(q.OLD_SDK/'Package.resolved') == q.LOCK, 'original R5 source changed')
    for sdk in (q.SDK, q.OLD_SDK):
        proc = subprocess.run(['git', '-C', str(sdk), 'symbolic-ref', '-q', 'HEAD'],
                              env=env, capture_output=True, timeout=30)
        require(proc.returncode == 1, 'source must be detached')
    for name, digest in q.HISTORICAL.items():
        require(regular(q.RUNS[7]/name) == digest, 'Run007 terminal hash mismatch')
    require(regular(q.DRIVERS[7]) == q.DRIVER007, 'Run007 driver mismatch')
    q.validate_run007(q.read_json(q.RUNS[7]/'summary.json'),
                      q.read_json(q.RUNS[7]/'debug-full.json'),
                      (q.RUNS[7]/'debug-full.stdout').read_text(errors='replace'))
    old = {n: inventory(r, d) for n, d in q.RUNS.items()}
    drivers = {n: regular(p) for n, p in q.DRIVERS.items()}
    r5.validate_run006_link(q.read_json(q.RUNS[6]/'preflight.json'), old, drivers,
                           ROOT_SCRATCH, ROOT_CACHE)
    q.validate_run007_link(q.read_json(q.RUNS[7]/'preflight.json'), old, drivers,
                           ROOT_SCRATCH, ROOT_CACHE)
    p = q.read_json(ARCHIVE/'preflight.json')
    require(p['status'] == 'READY_TO_ATTEMPT_NOT_QUALIFIED' and p['sdk'] == q.SDK_HEAD and
            p['tree'] == q.SDK_TREE and p['root_lock_sha256'] == q.LOCK and
            p['modes'] == ['debug'] and p['fixture_test_functions'] == 29 and
            p['fixture_minimum_cases'] == 34 and p['historical_terminal'] == q.HISTORICAL and
            p['historical_driver_sha256'] == q.DRIVER007 and
            p['run007_previous_receipts_by_run'] == {str(n): v for n, v in old.items()} and
            p['run007_previous_drivers_by_run'] == {str(n): v for n, v in drivers.items()},
            'Run004 preflight/history linkage mismatch')
    return old, drivers


def archive_bindings(env):
    require(ARCHIVE.is_dir() and ARCHIVE.resolve(strict=True) == ARCHIVE, 'invalid Run004 archive')
    for name in ('summary.json', 'debug-fixture-gate.json', 'debug-fixture-gate.classification.json'):
        require(not (ARCHIVE/name).exists() and not (ARCHIVE/name).is_symlink(),
                'Run004 is not the observed interrupted attempt: ' + name)
    stdout, stderr = ARCHIVE/'debug-fixture-gate.stdout', ARCHIVE/'debug-fixture-gate.stderr'
    require(regular(stdout) == 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' and
            stderr.stat().st_size == 16753 and
            'Build complete! (238.37 secs)' in stderr.read_text(errors='replace'),
            'Run004 interrupted gate observation differs')
    root_lock = q.read_json(q.SDK/'Package.resolved')
    require(len(q.pinned(root_lock)) == 27, 'root pin inventory')
    bindings, files = {}, {}
    for key, spec in q.PACKAGES.items():
        package, scratch = ARCHIVE/'packages'/key, ARCHIVE/'scratch'/key
        flags = common(package, scratch, ARCHIVE/'cache')
        resolve = ['swift', 'package', *flags[:-1], '--force-resolved-versions', 'resolve']
        receipt(ARCHIVE, key+'-staged-resolve', resolve)
        receipt(ARCHIVE, key+'-graph',
                ['swift', 'package', *flags, 'show-dependencies', '--format', 'json'])
        receipt(ARCHIVE, key+'-debug-build',
                ['swift', 'build', *flags, '--jobs', '2', '-c', 'debug'])
        receipt(ARCHIVE, key+'-debug-bin-path',
                ['swift', 'build', *flags, '-c', 'debug', '--show-bin-path'])
        src = q.SDK/spec['path']
        require(q.gitblob((src/'Package.swift').read_bytes()) == spec['manifest_blob'] and
                q.gitblob((src/'Package.resolved').read_bytes()) == spec['lock_blob'],
                'original manifest or lock identity differs')
        originals = [src/'Package.swift'] + sorted((src/'Sources').rglob('*.swift'))
        staged = [package/'Package.swift'] + sorted((package/'Sources').rglob('*.swift'))
        require({str(x.relative_to(src)) for x in originals} ==
                {str(x.relative_to(package)) for x in staged}, 'staged source inventory differs')
        for entry in originals:
            rel = entry.relative_to(src)
            data = q.source_staging_bytes(q.SDK, entry,
                         lambda p: r.git(q.SDK, 'rev-parse', 'HEAD:'+p, env=env))
            if rel == Path('Package.swift'):
                data = q.staged_manifest(data.decode('utf-8'), spec['old_rel'], q.SDK).encode('utf-8')
            actual = package/rel
            files[str(actual)] = regular(actual)
            require(actual.read_bytes() == data, 'staged source bytes differ: ' + str(actual))
        lock, state = package/'Package.resolved', scratch/'workspace-state.json'
        files[str(lock)], files[str(state)] = regular(lock), regular(state)
        pin_status = q.compare_staged_lock(root_lock, q.read_json(lock))
        audit = q.audit_staged_graph(q.read_json(ARCHIVE/(key+'-graph.stdout')),
                                    q.read_json(state), root_lock, q.SDK, package, scratch, r, env)
        require(pin_status == 'IDENTICAL_27_REMOTE_PINS' and
                audit == 'MATCH_LOCAL_SDK_AND_27_REMOTE_LOCKED_CHECKOUTS', 'archived fixture graph mismatch')
        binary, digest = bin_from_path((ARCHIVE/(key+'-debug-bin-path.stdout')).read_text(),
                                       scratch, spec['executable'])
        files[str(binary)] = digest
        resources = product_resources(binary.parent)
        files.update(resources)
        bindings[key] = {'path': str(binary), 'sha256': digest, 'bytes': binary.stat().st_size,
                         'resource_count': len(resources), 'graph': audit,
                         'sha256_scope': 'CURRENT_BYTES_REBOUND_AFTER_INTERRUPTION'}
    return bindings, files


def discovery_names(log):
    matches = {}
    for name in fc.EXPECTED:
        hits = [line for line in log.splitlines()
                if re.search(r'(?<![A-Za-z0-9_])'+re.escape(name)+r'(?=\(|\s|$)', line)]
        require(len(hits) == 1, 'expected one discovered function: ' + name)
        matches[name] = hits[0]
    return matches


def self_test():
    sample = '\n'.join('FixtureSuite/'+name+'()' for name in fc.EXPECTED)
    require(len(discovery_names(sample)) == 29, 'positive discovery fixture')
    count = 1
    for bad in (sample.split('\n', 1)[1], sample+'\n'+sample.splitlines()[0]):
        try:
            discovery_names(bad)
        except RuntimeError:
            count += 1
        else:
            raise RuntimeError('invalid discovery accepted')
    with tempfile.TemporaryDirectory() as td:
        run = Path(td).resolve()
        name, cmd = 'probe', ['swift', 'build']
        for stream in ('stdout', 'stderr'):
            (run/(name+'.'+stream)).write_text(stream)
        row = dict(stage=name, command=cmd, exit=0, reason='completed', cleanup='JOINED',
                   error_type=None, stdout_sha256=q.sha256(run/(name+'.stdout')),
                   stderr_sha256=q.sha256(run/(name+'.stderr')))
        p = run/(name+'.json')
        p.write_text(json.dumps(row))
        receipt(run, name, cmd); count += 1
        for field, value in (('exit', 1), ('cleanup', 'NOT_JOINED'), ('command', ['other']),
                             ('stdout_sha256', 'bad'), ('reason', 'timeout')):
            p.write_text(json.dumps(dict(row, **{field:value})))
            try:
                receipt(run, name, cmd)
            except RuntimeError:
                count += 1
            else:
                raise RuntimeError('invalid archived receipt accepted: '+field)
    print(f'P05_R6B_WARM_CONTROLS={count} PASS')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true')
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--host-window-confirmed', action='store_true')
    parser.add_argument('--reuse-warm-builds', action='store_true')
    args = parser.parse_args()
    require(not args.execute or (args.host_window_confirmed and args.reuse_warm_builds and
            not args.self_test), 'execute requires explicit warm reuse and exclusive host window')
    self_test()
    if args.self_test:
        return 0
    require(q.gitblob((HERE/'run_fixture_r6b.py').read_bytes()) == Q_BLOB, 'R3 helper identity mismatch')
    for name, sha in q.HERE_HELPERS.items():
        require(q.gitblob((HERE/name).read_bytes()) == sha, 'helper identity mismatch: '+name)
    q.self_test()
    fc.self_test()
    host = c.host_probe('x86_64')
    require(not host['reasons'], 'host/toolchain mismatch')
    require(not OUT.exists() and not OUT.is_symlink() and OUT.parent.resolve(strict=True) == q.ROOT,
            'Run005 path must be fresh')
    require(min(r.free(q.ROOT), r.free(Path('/')), r.free(q.SDK)) >= WARM_ENTRY,
            'warm 10 GiB entry guard (no fixture rebuild)')
    require(ROOT_SCRATCH.is_dir() and ROOT_CACHE.is_dir(), 'missing root warm build area')
    env = {'PATH':os.environ['PATH'], 'HOME':os.environ['HOME'], 'LANG':'C.UTF-8', 'LC_ALL':'C.UTF-8',
           'GIT_TERMINAL_PROMPT':'0', 'GIT_OPTIONAL_LOCKS':'0', 'GIT_CONFIG_GLOBAL':'/dev/null',
           'GIT_CONFIG_NOSYSTEM':'1'}
    history = preflight_history(env)
    bindings, bound_files = archive_bindings(env)
    archive_top = inventory(r, ARCHIVE)
    driver_hash = regular(Path(str(ARCHIVE)+'.driver.log'))
    def unchanged():
        require(preflight_history(env) == history, 'historical source/receipts changed')
        require(inventory(r, ARCHIVE) == archive_top and
                regular(Path(str(ARCHIVE)+'.driver.log')) == driver_hash, 'Run004 archive changed')
        require(all(regular(Path(p)) == h for p,h in bound_files.items()), 'bound fixture bytes changed')
    pre = dict(status='READY_FOR_WARM_RUNTIME_ATTEMPT_NOT_QUALIFIED', sdk=q.SDK_HEAD,
               tree=q.SDK_TREE, lock=q.LOCK, archive=str(ARCHIVE), archive_status='INTERRUPTED_NO_TERMINAL_RECEIPT',
               archive_receipts=archive_top, archive_driver_sha256=driver_hash,
               fixtures=bindings, bound_files=bound_files, host=host,
               entry_guard_bytes=WARM_ENTRY, live_guard_bytes=r.GUARD,
               mutable_root_scratch=str(ROOT_SCRATCH), mutable_root_cache=str(ROOT_CACHE),
               binary_build_time_hashes='NOT_PERSISTED_IN_RUN004', network_isolated=False)
    unchanged()
    print(json.dumps(pre, indent=2))
    if not args.execute:
        return 0
    r.enable_subreaper()
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for sub in ('home','tmp','cache'):
        (OUT/sub).mkdir()
    env.update(HOME=str(OUT/'home'), TMPDIR=str(OUT/'tmp'), XDG_CACHE_HOME=str(OUT/'cache'))
    (OUT/'preflight.json').write_text(json.dumps(pre, indent=2)+'\n')
    result = dict(status='HOLD', sdk=q.SDK_HEAD, tree=q.SDK_TREE, lock=q.LOCK,
                  scope='R6-B Debug warm replay only; no Release or RC1 admission', stages={},
                  fixtures=bindings, prior_run004_status='INTERRUPTED_NO_TERMINAL_RECEIPT')
    flags = common(q.SDK, ROOT_SCRATCH, ROOT_CACHE)
    def checkpoint():
        tmp = OUT/'checkpoint.tmp'
        tmp.write_text(json.dumps(result, indent=2)+'\n')
        tmp.replace(OUT/'checkpoint.json')
    def stage(name, cmd, timeout=5400, extra_env=None):
        unchanged()
        result['active_stage'] = name
        checkpoint()
        code = r.run_owned(cmd, name, timeout, q.SDK, OUT, dict(env, **(extra_env or {})))
        rec = q.read_json(OUT/(name+'.json'))
        result['stages'][name] = dict(exit=code, reason=rec['reason'], cleanup=rec['cleanup'])
        checkpoint()
        require(code == 0, name+' failed')
        receipt(OUT, name, cmd)
        unchanged()
        result.pop('active_stage', None)
        checkpoint()
    def graph(name):
        stage(name, ['swift','package',*flags,'show-dependencies','--format','json'], 600)
        result['stages'][name]['audit'] = r.audit(q.SDK, ROOT_SCRATCH, OUT/(name+'.stdout'), env)
        checkpoint()
    checkpoint()
    try:
        graph('root-graph-before')
        stage('root-debug-warm-build-tests', ['swift','build',*flags,'--jobs','2','-c','debug','--build-tests'])
        stage('root-debug-bin-path', ['swift','build',*flags,'-c','debug','--show-bin-path'], 120)
        product = Path((OUT/'root-debug-bin-path.stdout').read_text().strip())
        root_bound = product_resources(product)
        for target in TARGETS:
            binary, digest = bin_from_path(str(product), ROOT_SCRATCH, target+'-test-runner')
            root_bound[str(binary)] = digest
        result['root_bound_artifacts'] = root_bound
        checkpoint()
        stage('debug-discovery', ['swift','test',*flags,'--jobs','2','-c','debug','list','--skip-build'], 300)
        result['discovered_functions'] = discovery_names((OUT/'debug-discovery.stdout').read_text())
        checkpoint()
        def verify_root():
            require(all(regular(Path(p)) == h for p,h in root_bound.items()), 'root runner/resource bytes changed')
        verify_root()
        gate_env = {spec['env']: bindings[key]['path'] for key,spec in q.PACKAGES.items()}
        cmd = ['swift','test',*flags,'--jobs','2','-c','debug','--no-parallel','--skip-build',
               '--filter','|'.join(fc.EXPECTED)]
        try:
            stage('debug-fixture-gate', cmd, extra_env=gate_env)
        finally:
            a,b = OUT/'debug-fixture-gate.stdout', OUT/'debug-fixture-gate.stderr'
            if a.is_file() and b.is_file():
                report = fc.classify(a.read_text(errors='replace')+'\n'+b.read_text(errors='replace'))
                (OUT/'debug-fixture-gate.classification.json').write_text(json.dumps(report,indent=2)+'\n')
                result['gate'] = dict(clean=report['clean'], total_functions=report['total_functions'],
                                      minimum_cases=report['minimum_cases'])
                checkpoint()
        require(result['gate']['clean'], 'named runtime fixture gate HOLD')
        verify_root()
        graph('root-graph-after')
        verify_root()
        require(archive_bindings(env) == (bindings,bound_files), 'fixture graph/bytes changed')
        unchanged()
        result['status'] = SUCCESS
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        result['error'] = str(error)
    finally:
        try:
            unchanged()
            result['historical_receipts_and_fixture_bytes_unchanged'] = True
        except Exception as error:
            result['historical_receipts_and_fixture_bytes_unchanged'] = False
            result['integrity_error'] = str(error)
            result['status'] = 'INTEGRITY_FAIL'
        checkpoint()
        (OUT/'summary.json').write_text(json.dumps(result,indent=2)+'\n')
        print(json.dumps(result,indent=2))
    return 0 if result['status'] == SUCCESS else 1


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        print('HOLD:', type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
