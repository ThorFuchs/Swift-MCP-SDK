#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""P05-A: exact integrated Linux root checkpoint, not final release qualification."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys

SDK = '0d0027c5aef95a2cb4f74faaa6ac8d217172db8a'
TREE = '64df5126f1f9722d787df947edf1bdd62a2e8c03'
LOCK = '2fbd79899776f0a214fcd83907dfd65a5eea92da1ee8fad2f41f55fbc7eb6e16'
HERE = Path(__file__).resolve().parent
HELPERS = {'rc1_diagnostic.py': 'ea792924b1c690c382795470fc9c9f7f7efdded3',
           'qualification_support.py': '21ae112630b5e62d041b0c65a3f556742c32d3fb'}
# 35 new P01-P03 declarations + historical all-155-roots witness. The two
# parameterized functions each require two cases, not just a function marker.
FOCUS = dict.fromkeys('''sharedLedgerRejectsAtomicallyAtEachBoundaryAndRecovers
admissionCostArithmeticRejectsOverflow
mrtrKeepsOneReservationAcrossSuspendedHostAndContinuation
cancellationAndRefusalReleaseOnlyTheOwnedReservation
byteAndWorkAdmissionRefuseBeforeTransport
copiedTransportsShareCapacityBeforeHeadersAndRecoverAfterCancellation
aggregateByteRefusalPrecedesHostAndNetwork
receiverFailureRefundsCapacityAndAllowsNextExchange
stepUpKeepsOuterReservationAndRefundsEveryAttempt
oversizedAttemptHeaderRefusesBeforeWireAndRefundsEarlierHeaders
lateCatalogCannotPublishAndRetiredClientCannotDispatch
retirementDuringMRTRStopsLaterHandlersAndReplay
retirementInsideChallengePreventsRetryOnOldTransportAndCopies
unchangedLocalLifetimePreservesInitialChallengeAndStepUp
retirementDuringReceiverDoesNotReportExchangeSuccess
signOutRetiresTransportBindingButNotInitialLoginOrOrdinaryRefresh
identicalForeignManifestCannotAuthorizeLoadOrSupportingFileFetch
bootstrapInvalidatesOldAttemptsWithoutRetiringBindingUntilResponse
staleTransitionCompletionCannotUndoSignOutOrNewTransition
establishedTransportCannotReplayAfterAuthorizerChangesContext
priorAnonymousResponseRetiresBindingWhenLoginEstablishesCredentials
establishedScopeStepUpAndIssuerMigrationRetireWhilePreservingNewCredentials
stampedInitialHeadersAndRefreshStayBoundToSameGrant
refreshOnlyRetainsBindingForUnchangedKnownOrOmittedGrant
explicitRefreshScopeWithNoPreviousReportIsNotAssumedEqualToRequestedScope
establishedChallengeObtainsCredentialsButDoesNotReplayApplicationRequest
recursiveJSONValueAdmitsAllRepresentableKindsWithoutRounding
objectArrayAndCapabilitySettingsRetainTheirOwnShape
integerFieldsAndSamplingEnvelopeStayStrict
sharedRequestIDKindCheckPreservesExactAdmittedValues
samplingMetadataAndExtensionCapabilitiesKeepNullAndFractionalValues
serverErrorCodeMustBeRepresentableIntegerWhileOpaqueDataIsPreserved
lastMachineIntegerIsUsedOnceAndFurtherCallsRefuseWithoutDispatch
fractionalMetadataIDRefusesBeforeHeadersOrNetwork
nestedClientCapabilitySettingsAndDirectCancellationRespectWireKinds
frozenDefinitionWitnessesAndNegativeTypes'''.splitlines(), 1)
FOCUS['copiedTransportsShareCapacityBeforeHeadersAndRecoverAfterCancellation'] = 2
FOCUS['refreshOnlyRetainsBindingForUnchangedKnownOrOmittedGrant'] = 2
DURATION = r'[0-9]+(?:\.[0-9]+)? seconds?'


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def classify(text, focused):
    lines = text.splitlines()
    passes = {}
    for name, count in FOCUS.items():
        suffix = ' with 2 test cases' if count == 2 else ''
        pattern = r'✔ Test ' + re.escape(name) + r'\([^)]*\)' + suffix + r' passed after ' + DURATION + r'\.'
        hits = [line for line in lines if re.fullmatch(pattern, line)]
        passes[name] = hits[0] if len(hits) == 1 else None
    totals = [int(m.group(1)) for line in lines if (m := re.fullmatch(
        r'✔ Test run with ([0-9]+) tests?(?: in [0-9]+ suites?)? passed after ' + DURATION + r'\.', line))]
    adverse = [line for line in lines if line.startswith(('✘ ', '↷ ')) or
               (line.startswith(('✔ ', '◇ ')) and re.search(r'\b(?:known issues?|was cancelled|skipped)\b', line))]
    one_run = lines.count('◇ Test run started.') == 1
    count_ok = len(totals) == 1 and (totals[0] == len(FOCUS) if focused else totals[0] >= len(FOCUS))
    return {'named_pass_lines': passes, 'total_functions': totals, 'one_run': one_run,
            'adverse_test_outcomes': adverse, 'clean': bool(all(passes.values()) and count_ok and one_run and not adverse)}


def self_test():
    rows = ['◇ Test run started.'] + ['✔ Test ' + name + ('(_:)' if n == 2 else '()') +
            (' with 2 test cases' if n == 2 else '') + ' passed after 0.1 seconds.' for name, n in FOCUS.items()]
    terminal = f'✔ Test run with {len(FOCUS)} tests in 10 suites passed after 1 second.'
    good = '\n'.join(rows + [terminal])
    require(len(FOCUS) == 36 and sum(FOCUS.values()) == 38, 'unexpected focus inventory')
    require(classify(good, True)['clean'], 'positive focus')
    require(classify(good.replace(terminal, '✔ Test run with 999 tests passed after 1 second.'), False)['clean'], 'positive full')
    for bad in (good.replace(rows[1], ''), good + '\n' + rows[1], good.replace('with 2 test cases', 'with 1 test case'),
                good.replace('36 tests', '35 tests'), good.replace('36 tests', '37 tests'), good.replace('✔ Test ' + next(iter(FOCUS)), '✘ Test ' + next(iter(FOCUS))),
                good + '\n↷ Test unrelated() skipped.', good + '\n◇ Test run started.', good + '\n' + terminal):
        require(not classify(bad, True)['clean'], 'bad focus accepted')
    require(not classify(good.replace('36 tests', '35 tests'), False)['clean'], 'too few full tests')
    print('P05_FOCUS_CLASSIFIER_CHECKS=13 PASS; FUNCTIONS=36; MINIMUM_CASES=38')


def host_probe(arch):
    distro = platform.freedesktop_os_release() if platform.system() == 'Linux' else {}
    swift = subprocess.check_output(['swift', '--version'], text=True, timeout=30).strip()
    reasons = []
    if platform.system() != 'Linux' or platform.machine() != arch:
        reasons.append('native Linux architecture mismatch')
    if distro.get('ID') != 'ubuntu' or distro.get('VERSION_ID') != '24.04':
        reasons.append('Ubuntu 24.04 required')
    if not re.search(r'\bSwift version 6\.4\.2\b', swift) or arch + '-unknown-linux-gnu' not in swift:
        reasons.append('exact Swift 6.4.2 target required')
    return {'status': 'HOLD' if reasons else 'HOST_TOOLCHAIN_MATCH_ONLY', 'os': distro,
            'arch': platform.machine(), 'swift': swift, 'root_free_bytes': shutil.disk_usage('/').free,
            'reasons': reasons, 'native_sdk_tests': 'NOT_RUN'}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--sdk', type=Path)
    p.add_argument('--run-dir', type=Path)
    p.add_argument('--arch', choices=('x86_64', 'aarch64'), default='x86_64')
    p.add_argument('--host-check', action='store_true')
    p.add_argument('--self-test', action='store_true')
    p.add_argument('--execute', action='store_true')
    p.add_argument('--host-window-confirmed', action='store_true')
    a = p.parse_args()
    require(not ((a.self_test or a.host_check) and a.execute), 'isolated check cannot execute native work')
    if a.self_test:
        self_test()
        return 0
    host = host_probe(a.arch)
    print(json.dumps(host, indent=2))
    if host['reasons']:
        return 1
    if a.host_check:
        return 0
    require(a.sdk is not None and a.run_dir is not None, 'explicit source and fresh output required')
    for name, sha in HELPERS.items():
        data = (HERE / name).read_bytes()
        require(hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest() == sha, 'helper blob mismatch: ' + name)
    import rc1_diagnostic as r
    r.SDK, r.TREE, r.LOCK = SDK, TREE, LOCK
    sdk, out = a.sdk.resolve(strict=True), a.run_dir.resolve()
    require(out.parent.is_dir() and not out.exists() and not a.run_dir.is_symlink() and sdk not in (out, *out.parents), 'fresh external run directory required')
    env = {'PATH': os.environ['PATH'], 'HOME': os.environ['HOME'], 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8',
           'GIT_TERMINAL_PROMPT': '0', 'GIT_OPTIONAL_LOCKS': '0', 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1'}
    r.exact_source(sdk, env)
    r.pins(sdk)
    detached = subprocess.run(['git', '-C', str(sdk), 'symbolic-ref', '-q', 'HEAD'], env=env, capture_output=True, timeout=30)
    require(detached.returncode == 1, 'source must be detached')
    require(min(r.free(Path('/')), r.free(sdk), r.free(out.parent)) >= r.GUARD, 'initial 4 GiB guard')
    require(r.free(out.parent) >= 16 * r.GIB, '16 GiB build-volume entry guard')
    preflight = {'status': 'READY_TO_ATTEMPT_NOT_QUALIFIED', 'sdk': SDK, 'tree': TREE, 'lock': LOCK, 'host': host,
                 'build_free_bytes': r.free(out.parent), 'focus': FOCUS, 'network_isolated': False}
    print(json.dumps(preflight, indent=2))
    if not a.execute:
        return 0
    require(a.host_window_confirmed, 'operator must confirm exclusive host/toolchain/storage window')
    r.enable_subreaper()
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, r.note_signal)
    os.umask(0o077)
    out.mkdir(mode=0o700)
    for name in ('home', 'tmp', 'cache', 'scratch'):
        (out / name).mkdir()
    env.update(HOME=str(out / 'home'), TMPDIR=str(out / 'tmp'), XDG_CACHE_HOME=str(out / 'cache'))
    (out / 'preflight.json').write_text(json.dumps(preflight, indent=2) + '\n')
    os.chdir(sdk)
    scratch = out / 'scratch'
    common = ['--package-path', str(sdk), '--scratch-path', str(scratch), '--cache-path', str(out / 'cache')]
    package = ['swift', 'package', *common]
    graph = package + ['--disable-automatic-resolution', 'show-dependencies', '--format', 'json']
    result = {'status': 'HOLD', 'sdk': SDK, 'tree': TREE, 'lock': LOCK,
              'stages': {}, 'scope': 'Linux root checkpoint on provisional graph; not release admission'}

    def run(command, name, timeout):
        r.exact_source(sdk, env)
        status = r.run_owned(command, name, timeout, sdk, out, env)
        result['stages'][name] = {'exit': status}
        r.exact_source(sdk, env)
        require(status == 0, name + ' did not complete successfully')

    def audit(name):
        run(graph, name, 300)
        result['stages'][name]['audit'] = r.audit(sdk, scratch, out / (name + '.stdout'), env)

    def test(name, command, focused):
        run(command, name, 5400)
        log = (out / (name + '.stdout')).read_text(errors='replace') + '\n' + (out / (name + '.stderr')).read_text(errors='replace')
        classification = classify(log, focused)
        (out / (name + '.classification.json')).write_text(json.dumps(classification, indent=2) + '\n')
        require(classification['clean'], name + ' missing named evidence or adverse outcome')
        result['stages'][name]['classification'] = 'NAMED_WITNESSES_MATCH_PENDING_REVIEW'

    try:
        run(package + ['--force-resolved-versions', 'resolve'], 'resolve', 1200)
        audit('graph-before')
        for mode in ('debug', 'release'):
            flags = common + ['--disable-automatic-resolution', '--jobs', '2', '-c', mode]
            run(['swift', 'build', *flags], mode + '-build', 5400)
            cmd = ['swift', 'test', *flags, '--no-parallel']
            test(mode + '-focus', cmd + ['--filter', '|'.join(FOCUS)], True)
            run(['swift', 'test', *flags, 'list', '--skip-build'], mode + '-discovery', 300)
            test(mode + '-full', cmd + ['--skip-build'], False)
            audit('graph-after-' + mode)
        result['status'] = 'ROOT_CHECKPOINT_PENDING_INDEPENDENT_REVIEW'
        return 0
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        result['error'] = str(error)
        return 1
    finally:
        (out / 'summary.json').write_text(json.dumps(result, indent=2) + '\n')
        print(json.dumps(result, indent=2))
        print('Raw logs and receipts remain local. No conformance, external consumer, device or release admission implied.')


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.SubprocessError, KeyError, ValueError) as error:
        print('HOLD:', type(error).__name__, str(error), file=sys.stderr)
        sys.exit(1)
