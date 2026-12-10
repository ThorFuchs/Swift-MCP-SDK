# SPDX-License-Identifier: Apache-2.0
"""Fail-closed Swift Testing multi-target output classifier (P05 development gate)."""
import re

DURATION = r'[0-9]+(?:\.[0-9]+)? seconds?'
START = '◇ Test run started.'
END = re.compile(r'✔ Test run with ([0-9]+) tests?(?: in [0-9]+ suites?)? passed after ' + DURATION + r'\.')
PASS = re.compile(r'✔ Test (?!run with )(.+) passed after ' + DURATION + r'\.')


def classify(log, expected, focused):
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
        terminal = END.fullmatch(line)
        if terminal:
            count = int(terminal.group(1))
            if current is None:
                problems.append('terminal without start')
                continue
            if len(current) != count:
                problems.append('per-run function count mismatch')
            groups.append({'reported': count, 'observed': len(current)})
            current = None
            continue
        if PASS.fullmatch(line):
            if current is None:
                problems.append('test pass outside a run')
            else:
                current.append(line)
            markers.append(line)
    if current is not None:
        problems.append('run missing successful terminal')
    if not groups:
        problems.append('no completed Swift Testing runs')
    named = {}
    for name, count in expected.items():
        suffix = ' with 2 test cases' if count == 2 else ''
        pattern = re.compile(r'✔ Test ' + re.escape(name) + r'\([^)]*\)' + suffix + r' passed after ' + DURATION + r'\.')
        hits = [line for line in markers if pattern.fullmatch(line)]
        # Also refuse another terminal marker for this name with a different case count.
        any_count = [line for line in markers if line.startswith('✔ Test ' + name + '(')]
        named[name] = hits[0] if len(hits) == len(any_count) == 1 else None
    total = sum(g['reported'] for g in groups)
    count_ok = total == len(expected) if focused else total >= len(expected)
    return {'named_pass_lines': named, 'runs': groups, 'total_functions': total,
            'problems': problems, 'clean': bool(all(named.values()) and count_ok and not problems)}


def self_test():
    expected = {'alpha': 1, 'beta': 2, 'gamma': 1}
    a = '✔ Test alpha() passed after 0.001 seconds.'
    b = '✔ Test beta(_:) with 2 test cases passed after 0.002 seconds.'
    c = '✔ Test gamma() passed after 0.003 seconds.'
    e1 = '✔ Test run with 1 test in 1 suite passed after 1 second.'
    e2 = '✔ Test run with 2 tests in 1 suite passed after 1 second.'
    good = '\n'.join((START, a, e1, START, b, c, e2))
    extra = '\n'.join((good, START, '✔ Test other() passed after 0.001 seconds.', e1))
    positives = [(good, True), (extra, False)]
    negatives = [(extra, True)]
    for bad in (good.replace(a, ''), good.replace(a, a + '\n' + a),
                good.replace('with 2 test cases', 'with 1 test case'),
                good.replace(e2, e1), good.replace(e2, ''),
                good.replace(START, '', 1), good.replace(a, START + '\n' + a),
                good + '\n' + e1, good + '\n' + a,
                good + '\n✘ Test bad() failed after 1 second.',
                good + '\n↷ Test unrelated() skipped.',
                good + '\n✔ Test other() passed after 1 second with 1 known issue.',
                good + "\nTest Case 'test' failed (0.1 seconds).",
                good + '\nExecuted 3 tests, with 1 failure (0 unexpected)'):
        negatives.append((bad, True))
    for log, focused in positives:
        if not classify(log, expected, focused)['clean']:
            raise RuntimeError('positive multi-target classifier rejected')
    for log, focused in negatives:
        if classify(log, expected, focused)['clean']:
            raise RuntimeError('negative multi-target classifier accepted')
    print(f'P05_MULTITARGET_CLASSIFIER_CONTROLS={len(positives) + len(negatives)} PASS')
