#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""P05-A R5: MRTR runtime isolation, multi-target classification, warm recovery."""
import argparse
import copy
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = Path('/workspaces')
SDK = ROOT / 'rc1-p05-source-r1'
PRESERVED = {1: ROOT / 'rc1-p05-source-r1-red', 2: ROOT / 'rc1-p05-source-r2-red',
             3: ROOT / 'rc1-p05-source-r3-red', 4: ROOT / 'rc1-p05-source-r4-red'}
RUNS = {n: ROOT / f'rc1-p05-native-{n:03d}' for n in (3, 4, 5, 6)}
DRIVERS = {n: ROOT / f'rc1-p05-native-{n:03d}.driver.log' for n in RUNS}
OUT = ROOT / 'rc1-p05-native-007'
IDENTITY = {
    1: ('0d0027c5aef95a2cb4f74faaa6ac8d217172db8a', '64df5126f1f9722d787df947edf1bdd62a2e8c03'),
    2: ('cb5538683ed80110fd17fc66c7d67b6935c2c9b8', 'f9f2b0ff662c332f1c858ce318707eb1f2ae412d'),
    3: ('3f2db81fd7a7481c7f6475ca69a661e6d5b934c7', '1e7d93484c30df6c2c7b3e08d50857914241f552'),
    4: ('37feb1269b5841c0e22bd228baa2f912f1359b05', '479096130f854418a95e43d34efe5159c9dad4f1'),
    5: ('96cde36b1651e0205c260b6ac3cde08ec195bff4', 'fd0b0cf04cc1499b99aba378425ce809550ea389'),
}
TOOLING = '1c222ce240a6c6f8d180394fcc354f0fab25f7d8'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
AUDIT = 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS'
TEST = 'Tests/MCPClientTests/ClientAggregateAdmissionTests.swift'
TEST_BLOB = '4b8ee9e5e0d4454f7679e9812613155682e6f595'
DELTA = {TEST, 'Docs/Release/Proposals/RC1-P05-R4-WARM-RECOVERY.md',
         'Tools/Qualification/RemoteLinux/run_integrated_checkpoint_warm_r4.py'}
HELPERS = {'rc1_diagnostic.py': 'ea792924b1c690c382795470fc9c9f7f7efdded3',
           'qualification_support.py': '21ae112630b5e62d041b0c65a3f556742c32d3fb',
           'run_loopback_bearer_warm.py': '32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a',
           'run_integrated_checkpoint.py': 'ddf633d346a6bbe2e69dda60cdb46515b83e6f95',
           'run_integrated_checkpoint_warm.py': 'a15f4f5f608bb1e14823e66798d2d3b91f7a1241',
           'run_integrated_checkpoint_warm_r3.py': '022346de29babb8bbb481d60b9cca82dc42e3575',
           'run_integrated_checkpoint_warm_r4.py': '30462fffa12d77c1eac6015959bc7bfa14081a61',
           'p05_multitarget.py': '3f51128ddfcc27d4ee3b2f52633efe98145d3a7e'}
RED_STDOUT = 'd14957ae54e761fe238b1531d19f04c80e5f9f95e4622f8aa434260b36895509'
RED_STDERR = '379827294f40f82612649da99a656ecbb02a3b6949252f957abd5f8e94bfcbb5'
DRIVER003 = '6b36deaec4f1d76a4fe15369c15a9177d21c7325848ef02f46440dedcdb1ef33'
FAILED = ('mrtrKeepsOneReservationAcrossSuspendedHostAndContinuation',
          'retirementDuringMRTRStopsLaterHandlersAndReplay')
MRTR = dict.fromkeys((*FAILED, 'frozenMRTRRejectsExtensionInputBeforeHostAndRefundsCapacity',
                      'directExtensionHandlerPreservesRawParamsAndKey'), 1)
RED_STAGES = {'preserve-source': {'exit': 0}, 'checkout': {'exit': 0},
              'graph-before': {'exit': 0, 'audit': AUDIT}, 'debug-build': {'exit': 0},
              'debug-focus': {'exit': 1}}


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def validate_runtime_red(summary, stdout, stderr, receipts):
    require((summary['status'], summary['sdk'], summary['tree'], summary['lock'], summary['error']) ==
            ('HOLD', *IDENTITY[4], LOCK, 'debug-focus did not complete successfully')
            and summary['prior_receipts_unchanged'] is True, 'Run 006 summary identity mismatch')
    require(summary['stages'] == RED_STAGES, 'Run 006 stage inventory mismatch')
    require('Build complete! (74.62 secs)' in stderr and stdout.count('◇ Test run started.') >= 2,
            'Run 006 build/runtime witness missing')
    for name in FAILED:
        require(any(line.startswith(f'✘ Test {name}() recorded an issue ') and 'Caught error: .deadline' in line
                    for line in stdout.splitlines())
                and any(line.startswith(f'✘ Test {name}() failed after ') for line in stdout.splitlines()),
                'Run 006 named runtime RED missing: ' + name)
    require('MCPClientTests (Swift Testing)' in stdout, 'Run 006 failed target missing')
    require(receipts.get('debug-focus.stdout') == RED_STDOUT and receipts.get('debug-focus.stderr') == RED_STDERR,
            'Run 006 operator log digest mismatch')
    require({'summary.json', 'preflight.json'} | {f'{stage}.json' for stage in RED_STAGES} <= set(receipts),
            'missing Run 006 receipt')


def validate_run006_link(p, snapshots, hashes, scratch, cache):
    require((p['status'], p['sdk'], p['tree'], p['lock'], p['prior_sdk'], p['prior_tree'], p['prior_graph_audit']) ==
            ('READY_TO_ATTEMPT_NOT_QUALIFIED', *IDENTITY[4], LOCK, *IDENTITY[3], AUDIT)
            and p['historical_receipts_by_run'] == {str(n): snapshots[n] for n in (3, 4, 5)}
            and p['historical_driver_sha256_by_run'] == {str(n): hashes[n] for n in (3, 4, 5)}
            and p['scratch'] == str(scratch) and p['cache'] == str(cache)
            and p['cache_bytes_mutable'] is True, 'Run 006 historical evidence link mismatch')


def self_test():
    summary = dict(status='HOLD', sdk=IDENTITY[4][0], tree=IDENTITY[4][1], lock=LOCK,
                   error='debug-focus did not complete successfully', prior_receipts_unchanged=True,
                   stages=copy.deepcopy(RED_STAGES))
    diagnostics = [f'✘ Test {n}() recorded an issue at fixture.swift:1: Caught error: .deadline' for n in FAILED]
    failures = [f'✘ Test {n}() failed after 10.001 seconds with 1 issue.' for n in FAILED]
    stdout = '\n'.join(['◇ Test run started.', *diagnostics, *failures,
                       '◇ Test run started.', '  - MCPClientTests (Swift Testing)'])
    stderr = 'Build complete! (74.62 secs)'
    receipts = {f'{stage}.json': 'fixture' for stage in RED_STAGES}
    receipts.update({'summary.json': 'fixture', 'preflight.json': 'fixture',
                     'debug-focus.stdout': RED_STDOUT, 'debug-focus.stderr': RED_STDERR})
    validate_runtime_red(summary, stdout, stderr, receipts)
    count = 1

    def reject(fn, args):
        nonlocal count
        try:
            fn(*args)
        except RuntimeError:
            count += 1
            return
        raise RuntimeError('negative self-test accepted')

    for key in ('status', 'sdk', 'tree', 'lock', 'error', 'prior_receipts_unchanged', 'stages'):
        reject(validate_runtime_red, (dict(summary, **{key: 'wrong'}), stdout, stderr, receipts))
    for part in [*diagnostics, *failures, 'MCPClientTests (Swift Testing)']:
        reject(validate_runtime_red, (summary, stdout.replace(part, ''), stderr, receipts))
    reject(validate_runtime_red, (summary, stdout.replace('◇ Test run started.', '', 1), stderr, receipts))
    reject(validate_runtime_red, (summary, stdout, '', receipts))
    for key in ('debug-focus.stdout', 'debug-focus.stderr', 'checkout.json'):
        bad = dict(receipts); del bad[key]
        reject(validate_runtime_red, (summary, stdout, stderr, bad))
    snapshots = {n: {'fixture': str(n)} for n in (3, 4, 5, 6)}
    hashes = {n: f'd{n}' for n in snapshots}
    p = dict(status='READY_TO_ATTEMPT_NOT_QUALIFIED', sdk=IDENTITY[4][0], tree=IDENTITY[4][1], lock=LOCK,
             prior_sdk=IDENTITY[3][0], prior_tree=IDENTITY[3][1], prior_graph_audit=AUDIT,
             historical_receipts_by_run={str(n): snapshots[n] for n in (3, 4, 5)},
             historical_driver_sha256_by_run={str(n): hashes[n] for n in (3, 4, 5)},
             scratch='scratch', cache='cache', cache_bytes_mutable=True)
    validate_run006_link(p, snapshots, hashes, 'scratch', 'cache'); count += 1
    for key in p:
        reject(validate_run006_link, (dict(p, **{key: 'wrong'}), snapshots, hashes, 'scratch', 'cache'))
    print(f'P05_R5_EVIDENCE_CONTROLS={count} PASS')

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--execute', action='store_true')
    parser.add_argument('--reuse-scratch', action='store_true')
    parser.add_argument('--host-window-confirmed', action='store_true')
    parser.add_argument('--self-test', action='store_true')
    args = parser.parse_args()
    require(not args.execute or (args.reuse_scratch and args.host_window_confirmed and not args.self_test),
            'execute requires explicit mutable scratch reuse and exclusive host window; no self-test')
    if args.self_test:
        self_test()
        return 0
    for name, expected in HELPERS.items():
        data = (HERE / name).read_bytes()
        require(hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest() == expected,
                'helper blob mismatch: ' + name)
    import rc1_diagnostic as r
    import run_integrated_checkpoint as c
    import run_integrated_checkpoint_warm as r2
    import run_integrated_checkpoint_warm_r3 as r3
    import run_integrated_checkpoint_warm_r4 as r4
    import p05_multitarget as classifier
    from run_loopback_bearer_warm import inventory, read_json, verified_receipt
    require((c.SDK, c.TREE, c.LOCK) == (*IDENTITY[2], LOCK) and r.GUARD == 4 * r.GIB,
            'classifier identity or live guard mismatch')
    c.self_test()
    classifier.self_test()
    self_test()
    require(len(MRTR) == 4 and set(FAILED) <= set(c.FOCUS), 'unexpected MRTR inventory')
    host = c.host_probe('x86_64')
    require(not host['reasons'], 'host/toolchain mismatch: ' + str(host['reasons']))
    scratch, cache = RUNS[3] / 'scratch', RUNS[3] / 'cache'
    require(all(p.resolve(strict=True) == p and p.is_dir() for p in
                (ROOT, SDK, PRESERVED[1], PRESERVED[2], PRESERVED[3], *RUNS.values(), scratch, cache)), 'unexpected source/run/cache path')
    require(all(not p.exists() and not p.is_symlink() for p in (OUT, PRESERVED[4])), 'fresh run and preservation paths required')
    require(all(p.is_file() and not p.is_symlink() for p in DRIVERS.values()), 'missing prior redirected driver log')
    require(len({p.stat().st_dev for p in (ROOT, SDK, scratch, cache)}) == 1, 'build volume mismatch')
    require(min(r.free(Path('/')), r.free(ROOT), r.free(SDK)) >= 16 * r.GIB, '16 GiB entry guard')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8',
           'GIT_TERMINAL_PROMPT': '0', 'GIT_OPTIONAL_LOCKS': '0', 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1'}
    r.LOCK = LOCK
    def exact(n, path):
        r.SDK, r.TREE = IDENTITY[n]
        r.exact_source(path, env)
        detached = subprocess.run(['git', '-C', str(path), 'symbolic-ref', '-q', 'HEAD'], env=env, capture_output=True, timeout=30)
        require(detached.returncode == 1, 'source must be detached: ' + str(path))
    for n in (1, 2, 3):
        exact(n, PRESERVED[n])
    exact(4, SDK)
    old, new = IDENTITY[4][0], IDENTITY[5][0]
    def git(*parts): return r.git(SDK, *parts, env=env)
    require(git('rev-parse', new + '^') == TOOLING and git('rev-parse', TOOLING + '^') == old
            and git('rev-parse', new + '^{tree}') == IDENTITY[5][1], 'successor identity mismatch')
    require(set(git('diff', '--name-only', old, new).splitlines()) == DELTA
            and git('diff', '--name-only', TOOLING, new) == TEST
            and git('rev-parse', new + ':' + TEST) == TEST_BLOB, 'unexpected source delta')
    def snapshot(): return ({n: inventory(r, p) for n, p in RUNS.items()}, {n: r.digest(p) for n, p in DRIVERS.items()})
    snapshots, hashes = snapshot()
    require(hashes[3] == DRIVER003, 'Run 003 driver differs from operator return')
    for n in (4, 5):
        r4.validate_link(read_json(RUNS[n] / 'preflight.json'), n, snapshots, hashes, scratch, cache)
    validate_run006_link(read_json(RUNS[6] / 'preflight.json'), snapshots, hashes, scratch, cache)
    common = ['--package-path', str(SDK), '--scratch-path', str(scratch), '--cache-path', str(cache)]
    package = ['swift', 'package', *common]
    graph = package + ['--disable-automatic-resolution', 'show-dependencies', '--format', 'json']
    def flags(mode): return common + ['--disable-automatic-resolution', '--jobs', '2', '-c', mode]
    def tests(mode): return ['swift', 'test', *flags(mode), '--no-parallel']
    focus = ['--filter', '|'.join(c.FOCUS)]
    def preserve_command(n):
        return ['git', '-c', 'core.hooksPath=/dev/null', '-C', str(SDK), 'worktree', 'add', '--detach', str(PRESERVED[n]), IDENTITY[n][0]]
    def checkout_command(n):
        return ['git', '-c', 'core.hooksPath=/dev/null', '-C', str(SDK), 'switch', '--detach', IDENTITY[n][0]]
    verified_receipt(r, RUNS[3], 'resolve', package + ['--force-resolved-versions', 'resolve'], 0)
    for n, validator in ((3, r2.validate_red), (4, r3.validate_red), (5, r4.validate_red), (6, None)):
        path = RUNS[n]
        if n > 3:
            verified_receipt(r, path, 'preserve-source', preserve_command(n - 3), 0)
            verified_receipt(r, path, 'checkout', checkout_command(n - 2), 0)
        verified_receipt(r, path, 'graph-before', graph, 0)
        verified_receipt(r, path, 'debug-build', ['swift', 'build', *flags('debug')], 0)
        verified_receipt(r, path, 'debug-focus', tests('debug') + focus, 1)
        stderr = (path / 'debug-focus.stderr').read_text(errors='replace')
        stdout = (path / 'debug-focus.stdout').read_text(errors='replace')
        if n == 6:
            validate_runtime_red(read_json(path / 'summary.json'), stdout, stderr, snapshots[n])
        else:
            validator(read_json(path / 'summary.json'), stderr, snapshots[n], c.classify(stdout + '\n' + stderr, True))
        require(r.audit(SDK, scratch, path / 'graph-before.stdout', env) == AUDIT, 'historical graph mismatch')
    def preserved_receipts(): return snapshot() == (snapshots, hashes)
    require(preserved_receipts(), 'historical receipts changed')
    preflight = dict(status='READY_TO_ATTEMPT_NOT_QUALIFIED', sdk=new, tree=IDENTITY[5][1], lock=LOCK,
                     prior_sdk=old, prior_tree=IDENTITY[4][1], host=host, prior_graph_audit=AUDIT,
                     historical_receipts_by_run=snapshots, historical_driver_sha256_by_run=hashes,
                     scratch=str(scratch), cache=str(cache), cache_bytes_mutable=True, build_free_bytes=r.free(ROOT))
    print(json.dumps(preflight, indent=2))
    if not args.execute:
        return 0
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    OUT.mkdir(mode=0o700)
    for name in ('home', 'tmp'):
        (OUT / name).mkdir()
    env.update(HOME=str(OUT / 'home'), TMPDIR=str(OUT / 'tmp'), XDG_CACHE_HOME=str(cache))
    (OUT / 'preflight.json').write_text(json.dumps(preflight, indent=2) + '\n')
    result = dict(status='HOLD', sdk=new, tree=IDENTITY[5][1], lock=LOCK, stages={},
                  scope='P05-A warm root checkpoint on provisional graph; not release admission')
    def stage(command, name, timeout):
        code = r.run_owned(command, name, timeout, SDK, OUT, env)
        result['stages'][name] = {'exit': code}
        require(code == 0, name + ' did not complete successfully')
        verified_receipt(r, OUT, name, command, 0)
    def run(command, name, timeout):
        exact(5, SDK)
        try:
            stage(command, name, timeout)
        finally:
            exact(5, SDK)
    def audit(name):
        run(graph, name, 300)
        result['stages'][name]['audit'] = r.audit(SDK, scratch, OUT / (name + '.stdout'), env)
    def test(name, command, expected, focused):
        classification = None
        try:
            run(command, name, 5400)
        finally:
            stdout, stderr = OUT / (name + '.stdout'), OUT / (name + '.stderr')
            if stdout.is_file() and stderr.is_file():
                log = stdout.read_text(errors='replace') + '\n' + stderr.read_text(errors='replace')
                classification = classifier.classify(log, expected, focused)
                (OUT / (name + '.classification.json')).write_text(json.dumps(classification, indent=2) + '\n')
        require(classification is not None and classification['clean'], name + ' missing named evidence or adverse outcome')
        result['stages'][name]['classification'] = 'NAMED_WITNESSES_MATCH_PENDING_REVIEW'
    try:
        stage(preserve_command(4), 'preserve-source', 60)
        exact(4, PRESERVED[4])
        stage(checkout_command(5), 'checkout', 60)
        exact(5, SDK)
        os.chdir(SDK)
        audit('graph-before')
        for mode in ('debug', 'release'):
            run(['swift', 'build', *flags(mode)], mode + '-build', 5400)
            test(mode + '-mrtr', tests(mode) + ['--filter', '|'.join(MRTR)], MRTR, True)
            run(['swift', 'test', *flags(mode), 'list', '--skip-build'], mode + '-discovery', 300)
            test(mode + '-focus', tests(mode) + ['--skip-build'] + focus, c.FOCUS, True)
            test(mode + '-full', tests(mode) + ['--skip-build'], c.FOCUS, False)
            audit('graph-after-' + mode)
        for n in (1, 2, 3, 4):
            exact(n, PRESERVED[n])
        exact(5, SDK)
        result['status'] = 'ROOT_CHECKPOINT_PENDING_INDEPENDENT_REVIEW'
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        result['error'] = str(error)
    finally:
        try:
            result['prior_receipts_unchanged'] = preserved_receipts()
        except (RuntimeError, OSError, KeyError, ValueError, TypeError) as error:
            result['prior_receipts_unchanged'] = False
            result['integrity_error'] = str(error)
        if not result['prior_receipts_unchanged']:
            result['status'] = 'INTEGRITY_FAIL'
        (OUT / 'summary.json').write_text(json.dumps(result, indent=2) + '\n')
        print(json.dumps(result, indent=2))
    return 0 if result['status'] == 'ROOT_CHECKPOINT_PENDING_INDEPENDENT_REVIEW' else 1


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        print('HOLD:', type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
