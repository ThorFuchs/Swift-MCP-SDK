#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fail-closed multi-target Swift Testing classification of the 29 R6-B fixture contracts."""
import re

# Exactly the functions that failed for missing native fixture binary prerequisites in Run 007.
# The malformed framing function has six parameterized cases; the other 28 have one.
NAMES = '''fragmentedCoalescedExactIDsAndProtocolOnlyStdout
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
idleReadDeadlineAndRepeatedSubprocessCleanup
listenOverStdioAcknowledgesAndCancelsCleanly
pendingRequestLimitAndOversizedMessagesFailClosed
aTransportCanBeRunAgainAfterTheServerExited
concurrentRequestsProgressAndShutdownOverOneChannel
cancellingACallNotifiesTheServerAndKeepsTheChannelUsable
abnormalExitFailsActiveProviderAndListenWithoutGracefulTerminal
receiverFailureReleasesRealSubscriptionAndRecovers
hostRunCancellationJoinsChildAndEndsIndependentExchange
sameTransportReusesRetiredExactIdentityOnlyAfterAbnormalRunJoins
realProviderCancellationExitsWhileChannelRemainsOpen
clientListenCancellationReleasesHubBeforeProcessShutdown
realServerEOFClosesListenWithExactCancellationAndTerminal
realStdioExampleFragmentsErrorsSilenceCancellationAndBackpressure
standaloneStdioSignalCancelsOwnedProviderAndJoins'''.splitlines()
EXPECTED = dict.fromkeys(NAMES, 1)
EXPECTED['malformedFramingPoisonsOnlyOwnedChild'] = 6
DURATION = r'[0-9]+(?:\.[0-9]+)? seconds?'
START = '◇ Test run started.'
END = re.compile(r'✔ Test run with ([0-9]+) tests?(?: in [0-9]+ suites?)? passed after ' + DURATION + r'\.')
PASS = re.compile(r'✔ Test (?!run with )(.+) passed after ' + DURATION + r'\.')


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def classify(log, expected=EXPECTED):
    groups, problems, markers = [], [], []
    current = None
    for line in log.splitlines():
        if line.startswith(('✘ ', '↷ ')) or (line.startswith(('✔ ', '◇ ')) and re.search(r'\b(?:known issues?|was cancelled|skipped)\b', line)):
            problems.append(line)
        if re.search(r'^Test Case .* (?:failed|skipped)\b', line) or re.search(r'Executed \d+ tests?, with [1-9]\d* failures?', line):
            problems.append(line)
        if line == START:
            if current is not None:
                problems.append('nested or unclosed Swift Testing run')
            current = []
            continue
        m = END.fullmatch(line)
        if m:
            if current is None:
                problems.append('terminal without start')
                continue
            n = int(m.group(1))
            if len(current) != n:
                problems.append('per-run function count mismatch')
            groups.append({'reported': n, 'observed': len(current)})
            current = None
            continue
        if PASS.fullmatch(line):
            if current is None:
                problems.append('pass outside a run')
            else:
                current.append(line)
            markers.append(line)
    if current is not None:
        problems.append('run missing terminal')
    if not groups:
        problems.append('no completed Swift Testing runs')
    named = {}
    for name, count in expected.items():
        pattern = re.compile(r'✔ Test ' + re.escape(name) + r'\([^)]*\)' +
            (f' with {count} test cases' if count > 1 else '') + r' passed after ' + DURATION + r'\.')
        hits = [line for line in markers if pattern.fullmatch(line)]
        all_markers = [line for line in markers if line.startswith('✔ Test ' + name + '(')]
        named[name] = hits[0] if len(hits) == len(all_markers) == 1 else None
    total = sum(g['reported'] for g in groups)
    problems.extend('unexpected successful function: ' + line for line in markers
                    if not any(line.startswith('✔ Test ' + name + '(') for name in expected))
    return {'named_pass_lines': named, 'runs': groups, 'total_functions': total,
            'minimum_cases': sum(expected.values()), 'problems': problems,
            'clean': bool(len(expected) == total and all(named.values()) and not problems)}


def self_test():
    require(len(EXPECTED) == 29 and sum(EXPECTED.values()) == 34, 'unexpected R6-B contract inventory')
    a = '✔ Test alpha() passed after 0.001 seconds.'
    b = '✔ Test beta(_:) with 6 test cases passed after 0.002 seconds.'
    c = '✔ Test gamma() passed after 0.003 seconds.'
    e1 = '✔ Test run with 1 test in 1 suite passed after 1 second.'
    e2 = '✔ Test run with 2 tests in 1 suite passed after 1 second.'
    good = '\n'.join((START, a, e1, START, b, c, e2))
    expected = {'alpha': 1, 'beta': 6, 'gamma': 1}
    require(classify(good, expected)['clean'], 'positive multi-target classification')
    count = 1
    bads = [good.replace(a, ''), good.replace(a, a + '\n' + a),
            good.replace('with 6 test cases', 'with 5 test cases'),
            good.replace(e2, e1), good.replace(e2, ''),
            good.replace(START, '', 1), good.replace(a, START + '\n' + a),
            good + '\n' + e1, good + '\n' + a,
            good + '\n✘ Test bad() failed after 1 second.',
            good + '\n↷ Test unrelated() skipped.',
            good + '\n✔ Test other() passed after 0.001 seconds.',
            good.replace(b, b.replace('beta', 'other')),
            good + '\nTest Case test failed (0.1 seconds).',
            good + '\nExecuted 3 tests, with 1 failure (0 unexpected)']
    for bad in bads:
        require(not classify(bad, expected)['clean'], 'negative classifier witness accepted')
        count += 1
    print(f'P05_R6B_CLASSIFIER_CONTROLS={count} PASS')


if __name__ == '__main__':
    self_test()
