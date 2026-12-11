# SPDX-License-Identifier: Apache-2.0
"""Bounded v4 pin-map transition and explicit STDIO seed contract."""
from copy import deepcopy
import hashlib
import json
from sec04_contract import require, pins


def expected_lock(before, spec):
    old = pins(before)
    require(len(old) == spec['pinCount'], 'baseline pin count')
    expected = deepcopy(old)
    changes = set()
    for c in spec['intendedPinChanges']:
        name = c['identity']
        require(name not in changes and name in old, 'unexpected planned pin')
        prior = old[name]
        require(prior['location'] == c['location'] and
                prior['state'] == {'version': c['oldVersion'], 'revision': c['oldRevision']},
                'baseline pin mismatch: ' + name)
        state = {'version': c['expectedVersion'], 'revision': c['expectedRevision']}
        require(state != prior['state'], 'no-op planned change: ' + name)
        expected[name] = {**prior, 'state': state}
        changes.add(name)
    additions = pins({'version': 3, 'pins': spec['intendedPinAdditions']})
    require(not (additions.keys() & old.keys()), 'planned addition overlaps baseline')
    require(all(set(p) == {'identity', 'kind', 'location', 'state'} for p in additions.values()),
            'noncanonical addition fields')
    expected.update(deepcopy(additions))
    require(len(expected) == spec['targetPinCount'], 'target pin count')
    mode = spec['resolutionMode']
    require((mode == 'CANONICAL_ROOT_SEEDED' and bool(additions)) or
            (mode == 'NATIVE_FROM_BASELINE' and not additions), 'resolution mode/addition mismatch')
    result = {**deepcopy(before), 'pins': [expected[k] for k in sorted(expected)]}
    pins(result)  # validate all resulting version/revision records
    return result


def compare_v4(before, after, spec):
    old, actual = pins(before), pins(after)
    expected = pins(expected_lock(before, spec))
    delta = {'added': sorted(actual.keys() - old.keys()),
             'removed': sorted(old.keys() - actual.keys()),
             'changed': sorted(k for k in old.keys() & actual.keys() if old[k] != actual[k]),
             'expected_changes': sorted(c['identity'] for c in spec['intendedPinChanges']),
             'expected_additions': sorted(c['identity'] for c in spec['intendedPinAdditions']),
             'unexpected': sorted(k for k in actual.keys() | expected.keys()
                                  if actual.get(k) != expected.get(k))}
    return actual == expected, delta


def manifest_origin_hash(manifest_bytes):
    require(isinstance(manifest_bytes, bytes) and bool(manifest_bytes), 'invalid single-root manifest bytes')
    return hashlib.sha256(manifest_bytes).hexdigest()


def seed_bytes(before, spec, audited_root_pins, manifest_bytes):
    require(spec['resolutionMode'] == 'CANONICAL_ROOT_SEEDED', 'seed not authorized for package')
    expected = expected_lock(before, spec)
    require(pins(expected) == audited_root_pins, 'seed differs from audited root')
    require(isinstance(before.get('originHash'), str), 'missing baseline origin hash')
    # Harness-computed metadata, not a claim that SwiftPM rewrote the seed.
    expected['originHash'] = manifest_origin_hash(manifest_bytes)
    return (json.dumps(expected, indent=2, sort_keys=True) + '\n').encode('utf-8')


def origin_evidence(after, manifest_bytes, seed=None):
    expected = manifest_origin_hash(manifest_bytes)
    actual = json.loads(after)['originHash']
    require(actual == expected, 'resolved lock origin hash does not match single-root manifest')
    if seed is not None:
        require(json.loads(seed)['originHash'] == expected, 'seed origin hash mismatch')
    return {'originHash': actual,
            'originHashInput': 'SINGLE_ROOT_MANIFEST_SHA256',
            'seedOriginHashSource': 'HARNESS_COMPUTED' if seed is not None else None,
            'seedBytesRetained': after == seed if seed is not None else None}


def self_test_v4():
    count = 0
    def check(value):
        nonlocal count
        require(value, 'v4 synthetic control failure')
        count += 1
    def rejects(fn):
        try:
            fn()
        except (ValueError, KeyError, TypeError, OSError):
            check(True)
        else:
            raise ValueError('v4 negative control accepted')
    def pin(name, version, revision):
        return {'identity': name, 'kind': 'remoteSourceControl',
                'location': 'https://example.invalid/' + name + '.git',
                'state': {'version': version, 'revision': revision * 40}}
    a, b, c = pin('a', '1.0.0', 'a'), pin('b', '1.0.0', 'b'), pin('c', '2.0.0', 'c')
    before = {'version': 3, 'originHash': 'historical', 'pins': [a, b]}
    change = {'identity': 'a', 'location': a['location'], 'oldVersion': '1.0.0',
              'oldRevision': 'a'*40, 'expectedVersion': '2.0.0', 'expectedRevision': 'd'*40}
    spec = {'pinCount': 2, 'targetPinCount': 3, 'resolutionMode': 'CANONICAL_ROOT_SEEDED',
            'intendedPinChanges': [change], 'intendedPinAdditions': [c]}
    snapshot = deepcopy(before)
    expected = expected_lock(before, spec)
    root = pins(expected)
    check(len(root) == 3 and root['a']['state'] == {'version': '2.0.0', 'revision': 'd'*40})
    check(root['b'] == b and root['c'] == c)
    check(before == snapshot and expected['originHash'] == before['originHash'])
    ok, delta = compare_v4(before, expected, spec)
    check(ok and delta == {'added': ['c'], 'removed': [], 'changed': ['a'],
                           'expected_changes': ['a'], 'expected_additions': ['c'], 'unexpected': []})
    check(compare_v4(before, {**expected, 'originHash': 'native', 'pins': list(reversed(expected['pins']))}, spec)[0])
    manifest = b'// synthetic single-root manifest\n'
    origin = hashlib.sha256(manifest).hexdigest()
    seed = seed_bytes(before, spec, root, manifest)
    check(json.loads(seed) == {**expected, 'originHash': origin} and
          seed == seed_bytes(before, spec, root, manifest))
    check(before['originHash'] == 'historical' and json.loads(seed)['originHash'] == origin)
    check(origin_evidence(seed, manifest, seed) ==
          {'originHash': origin, 'originHashInput': 'SINGLE_ROOT_MANIFEST_SHA256',
           'seedOriginHashSource': 'HARNESS_COMPUTED', 'seedBytesRetained': True})
    rewritten = json.dumps(json.loads(seed)).encode('utf-8')
    check(origin_evidence(rewritten, manifest, seed)['seedBytesRetained'] is False)
    check(origin_evidence(rewritten, manifest)['seedOriginHashSource'] is None)
    check(origin_evidence(rewritten, manifest)['seedBytesRetained'] is None)
    rejects(lambda: origin_evidence(seed, manifest + b' '))
    rejects(lambda: origin_evidence(seed, manifest, json.dumps(expected).encode('utf-8')))
    rejects(lambda: origin_evidence(json.dumps(expected).encode('utf-8'), manifest, seed))
    rejects(lambda: seed_bytes(before, spec, root, b''))
    rejects(lambda: seed_bytes(before, spec, root, 'not bytes'))
    for wrong in (pin('c', '2.1.0', 'e'), {**c, 'location': 'https://example.invalid/fork.git'},
                  pin('c', '2.0.0', 'f')):
        bad = {**expected, 'pins': [root['a'], b, wrong]}
        ok, delta = compare_v4(before, bad, spec)
        check(not ok and delta['unexpected'] == ['c'])
    for rows in ([root['a'], b], [root['a'], c], [root['a'], b, c, pin('d', '1.0.0', 'e')],
                 [a, b, c], [root['a'], pin('b', '1.1.0', 'e'), c]):
        check(not compare_v4(before, {**expected, 'pins': rows}, spec)[0])
    rejects(lambda: compare_v4(before, {**expected, 'pins': [root['a'], b, c, c]}, spec))
    for bad_spec in ({**spec, 'pinCount': 3}, {**spec, 'targetPinCount': 4},
                     {**spec, 'intendedPinAdditions': [b]},
                     {**spec, 'intendedPinAdditions': [c,c]},
                     {**spec, 'intendedPinAdditions': [{**c, 'extra': True}]},
                     {**spec, 'intendedPinChanges': [change,change]},
                     {**spec, 'intendedPinChanges': [{**change, 'oldVersion': '0.0.0'}]},
                     {**spec, 'intendedPinChanges': [{**change, 'expectedVersion': '1.0.0', 'expectedRevision': 'a'*40}]},
                     {**spec, 'resolutionMode': 'NATIVE_FROM_BASELINE'},
                     {**spec, 'resolutionMode': 'UNKNOWN'}):
        rejects(lambda: expected_lock(before, bad_spec))
    rejects(lambda: seed_bytes(before, spec, {**root, 'c': pin('c', '2.1.0', 'e')}, manifest))
    rejects(lambda: seed_bytes(before, spec, {k:v for k,v in root.items() if k != 'c'}, manifest))
    rejects(lambda: seed_bytes({k:v for k,v in before.items() if k != 'originHash'}, spec, root, manifest))
    native = {**spec, 'targetPinCount': 2, 'intendedPinAdditions': [], 'resolutionMode': 'NATIVE_FROM_BASELINE'}
    check(compare_v4(before, expected_lock(before, native), native)[0])
    rejects(lambda: seed_bytes(before, native, root, manifest))
    rejects(lambda: expected_lock(before, {**native, 'resolutionMode': 'CANONICAL_ROOT_SEEDED'}))
    print(f'SEC04_V4_GRAPH_CONTROLS={count} PASS')


if __name__ == '__main__':
    self_test_v4()
