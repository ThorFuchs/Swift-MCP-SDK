#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""P05-A R2: reuse Run 003 build data; preserve original receipts, not cache bytes."""
import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = Path('/workspaces')
SDK = ROOT / 'rc1-p05-source-r1'
PRESERVED = ROOT / 'rc1-p05-source-r1-red'
PRIOR = ROOT / 'rc1-p05-native-003'
DRIVER = ROOT / 'rc1-p05-native-003.driver.log'
OUT = ROOT / 'rc1-p05-native-004'
OLD = '0d0027c5aef95a2cb4f74faaa6ac8d217172db8a'
OLD_TREE = '64df5126f1f9722d787df947edf1bdd62a2e8c03'
R1 = 'a71b5d223b1596d6897b68c432fcb525c120f21d'
NEW = 'cb5538683ed80110fd17fc66c7d67b6935c2c9b8'
NEW_TREE = 'f9f2b0ff662c332f1c858ce318707eb1f2ae412d'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
AUDIT = 'MATCH_27_GRAPH_WORKSPACE_LOCK_AND_CLEAN_CHECKOUTS'
TEST = 'Tests/MCPHTTPClientTests/HTTPClientTransportTests.swift'
DELTA = {TEST, 'Docs/Release/Proposals/RC1-P05-R1-TEST-COMPILATION.md',
         'Tools/Qualification/RemoteLinux/run_integrated_checkpoint.py'}
HELPERS = {'rc1_diagnostic.py': 'ea792924b1c690c382795470fc9c9f7f7efdded3',
           'qualification_support.py': '21ae112630b5e62d041b0c65a3f556742c32d3fb',
           'run_loopback_bearer_warm.py': '32ed7c1b897dd12e861ba2688d7fc4c0e87fac0a',
           'run_integrated_checkpoint.py': 'ddf633d346a6bbe2e69dda60cdb46515b83e6f95'}


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def validate_red(prior, log, original, focus):
    require(prior['status'] == 'HOLD' and prior['sdk'] == OLD and prior['tree'] == OLD_TREE
            and prior['lock'] == LOCK and prior['error'] == 'debug-focus did not complete successfully',
            'Run 003 summary identity mismatch')
    require(prior['stages'] == {'resolve': {'exit': 0}, 'graph-before': {'exit': 0, 'audit': AUDIT},
                                'debug-build': {'exit': 0}, 'debug-focus': {'exit': 1}},
            'Run 003 stage inventory mismatch')
    require(TEST + ':313:112' in log and 'errors thrown from here are not handled' in log
            and 'error: Build failed' in log and not focus['one_run'], 'expected native compile RED missing')
    require({'summary.json', 'debug-focus.json', 'debug-build.json', 'preflight.json'} <= set(original),
            'missing prior receipt')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--execute', action='store_true')
    p.add_argument('--reuse-scratch', action='store_true')
    p.add_argument('--host-window-confirmed', action='store_true')
    args = p.parse_args()
    require(not args.execute or (args.reuse_scratch and args.host_window_confirmed),
            'explicit mutable scratch reuse and exclusive host window required')
    import hashlib
    for name, sha in HELPERS.items():
        data = (HERE / name).read_bytes()
        require(hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest() == sha,
                'helper blob mismatch: ' + name)
    import rc1_diagnostic as r
    import run_integrated_checkpoint as c
    from run_loopback_bearer_warm import inventory, read_json, verified_receipt
    require((c.SDK, c.TREE, c.LOCK) == (NEW, NEW_TREE, LOCK) and r.GUARD == 4 * r.GIB,
            'launcher identity or live guard mismatch')
    c.self_test()
    host = c.host_probe('x86_64')
    require(not host['reasons'], 'host/toolchain mismatch: ' + str(host['reasons']))
    scratch, cache = PRIOR / 'scratch', PRIOR / 'cache'
    require(all(p.resolve(strict=True) == p and p.is_dir() for p in (ROOT, SDK, PRIOR, scratch, cache)),
            'unexpected source/run/cache path')
    require(all(not p.exists() and not p.is_symlink() for p in (OUT, PRESERVED)), 'new paths required')
    require(DRIVER.is_file() and not DRIVER.is_symlink(), 'missing prior redirected driver log')
    require(len({p.stat().st_dev for p in (SDK, scratch, cache, ROOT)}) == 1, 'build volume mismatch')
    require(min(r.free(Path('/')), r.free(ROOT), r.free(SDK)) >= 16 * r.GIB, '16 GiB entry guard')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8',
           'GIT_TERMINAL_PROMPT': '0', 'GIT_OPTIONAL_LOCKS': '0', 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1'}
    r.SDK, r.TREE, r.LOCK = OLD, OLD_TREE, LOCK
    r.exact_source(SDK, env)
    detached = subprocess.run(['git', '-C', str(SDK), 'symbolic-ref', '-q', 'HEAD'], env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, 'source must be detached')
    def git(*parts): return r.git(SDK, *parts, env=env)
    require(git('rev-parse', NEW + '^') == R1 and git('rev-parse', R1 + '^') == OLD
            and git('rev-parse', NEW + '^{tree}') == NEW_TREE, 'successor identity mismatch')
    require(set(git('diff', '--name-only', OLD, NEW).splitlines()) == DELTA
            and git('diff', '--name-only', R1, NEW) == TEST
            and git('rev-parse', NEW + ':' + TEST) == '35670a2b012860a7886f72d5918222787758fbec', 'unexpected source delta')
    original, driver_hash = inventory(r, PRIOR), r.digest(DRIVER)
    common = ['--package-path', str(SDK), '--scratch-path', str(scratch), '--cache-path', str(cache)]
    package = ['swift', 'package', *common]
    graph = package + ['--disable-automatic-resolution', 'show-dependencies', '--format', 'json']
    def flags(mode): return common + ['--disable-automatic-resolution', '--jobs', '2', '-c', mode]
    def tests(mode): return ['swift', 'test', *flags(mode), '--no-parallel']
    focus = ['--filter', '|'.join(c.FOCUS)]
    verified_receipt(r, PRIOR, 'resolve', package + ['--force-resolved-versions', 'resolve'], 0)
    verified_receipt(r, PRIOR, 'graph-before', graph, 0)
    verified_receipt(r, PRIOR, 'debug-build', ['swift', 'build', *flags('debug')], 0)
    verified_receipt(r, PRIOR, 'debug-focus', tests('debug') + focus, 1)
    raw_red = (PRIOR / 'debug-focus.stderr').read_text(errors='replace')
    old_output = (PRIOR / 'debug-focus.stdout').read_text(errors='replace') + '\n' + raw_red
    validate_red(read_json(PRIOR / 'summary.json'), raw_red, original, c.classify(old_output, True))
    require(r.audit(SDK, scratch, PRIOR / 'graph-before.stdout', env) == AUDIT, 'prior graph mismatch')
    def preserved_receipts(): return inventory(r, PRIOR) == original and r.digest(DRIVER) == driver_hash
    require(preserved_receipts(), 'prior receipts changed')
    preflight = {'status': 'READY_TO_ATTEMPT_NOT_QUALIFIED', 'sdk': NEW, 'tree': NEW_TREE, 'lock': LOCK,
                 'prior_sdk': OLD, 'prior_tree': OLD_TREE, 'host': host, 'prior_driver_sha256': driver_hash,
                 'prior_receipts': original, 'prior_graph_audit': AUDIT, 'scratch': str(scratch),
                 'cache': str(cache), 'cache_bytes_mutable': True, 'build_free_bytes': r.free(ROOT)}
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
    result = {'status': 'HOLD', 'sdk': NEW, 'tree': NEW_TREE, 'lock': LOCK, 'stages': {},
              'scope': 'P05-A warm root checkpoint on provisional graph; not release admission'}
    def stage(command, name, timeout):
        code = r.run_owned(command, name, timeout, SDK, OUT, env)
        result['stages'][name] = {'exit': code}
        require(code == 0, name + ' did not complete successfully')
        verified_receipt(r, OUT, name, command, 0)
    def run(command, name, timeout):
        r.exact_source(SDK, env)
        stage(command, name, timeout)
        r.exact_source(SDK, env)
    def audit(name):
        run(graph, name, 300)
        result['stages'][name]['audit'] = r.audit(SDK, scratch, OUT / (name + '.stdout'), env)
    def test(name, command, focused):
        run(command, name, 5400)
        log = (OUT / (name + '.stdout')).read_text(errors='replace') + '\n' + (OUT / (name + '.stderr')).read_text(errors='replace')
        classification = c.classify(log, focused)
        (OUT / (name + '.classification.json')).write_text(json.dumps(classification, indent=2) + '\n')
        require(classification['clean'], name + ' missing named evidence or adverse outcome')
        result['stages'][name]['classification'] = 'NAMED_WITNESSES_MATCH_PENDING_REVIEW'
    try:
        stage(['git', '-c', 'core.hooksPath=/dev/null', '-C', str(SDK), 'worktree', 'add', '--detach', str(PRESERVED), OLD], 'preserve-source', 60)
        r.exact_source(PRESERVED, env)
        stage(['git', '-c', 'core.hooksPath=/dev/null', '-C', str(SDK), 'switch', '--detach', NEW], 'checkout', 60)
        r.SDK, r.TREE = NEW, NEW_TREE
        r.exact_source(SDK, env)
        os.chdir(SDK)
        audit('graph-before')
        for mode in ('debug', 'release'):
            run(['swift', 'build', *flags(mode)], mode + '-build', 5400)
            test(mode + '-focus', tests(mode) + focus, True)
            run(['swift', 'test', *flags(mode), 'list', '--skip-build'], mode + '-discovery', 300)
            test(mode + '-full', tests(mode) + ['--skip-build'], False)
            audit('graph-after-' + mode)
        result['status'] = 'ROOT_CHECKPOINT_PENDING_INDEPENDENT_REVIEW'
        return 0
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        result['error'] = str(error)
        return 1
    finally:
        result['prior_receipts_unchanged'] = preserved_receipts()
        if not result['prior_receipts_unchanged']:
            result['status'] = 'INTEGRITY_FAIL'
        (OUT / 'summary.json').write_text(json.dumps(result, indent=2) + '\n')
        print(json.dumps(result, indent=2))
        require(result['prior_receipts_unchanged'], 'prior receipts changed')


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError, TypeError) as error:
        print('HOLD:', type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
