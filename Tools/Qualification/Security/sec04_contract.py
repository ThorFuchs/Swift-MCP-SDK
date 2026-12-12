# SPDX-License-Identifier: Apache-2.0
"""Pure SEC04 pin-delta and local-package identity contracts."""
from copy import deepcopy
from pathlib import Path
import re
import tempfile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def pins(lock):
    require(lock['version'] == 3, 'unexpected lock version')
    rows = lock['pins']
    result = {p['identity']: p for p in rows}
    require(len(rows) == len(result) and all(
        p['kind'] == 'remoteSourceControl' and set(p['state']) == {'version', 'revision'}
        and isinstance(p['state']['version'], str) and p['state']['version']
        and re.fullmatch('[0-9a-f]{40}', p['state']['revision']) for p in rows),
        'noncanonical pin inventory')
    return result


def compare(before, after, spec):
    old, actual = pins(before), pins(after)
    expected = dict(old)
    require(len(old) == spec['pinCount'], 'baseline pin count')
    changes = []
    for c in spec['intendedPinChanges']:
        name = c['identity']
        require(name not in changes and name in old, 'unexpected planned pin')
        prior = old[name]
        require(prior['location'] == c['location'] and
                prior['state'] == {'version': c['oldVersion'], 'revision': c['oldRevision']},
                'baseline pin mismatch: ' + name)
        expected[name] = {**prior, 'state': {'version': c['expectedVersion'],
                                             'revision': c['expectedRevision']}}
        changes.append(name)
    delta = {'added': sorted(actual.keys() - old.keys()),
             'removed': sorted(old.keys() - actual.keys()),
             'changed': sorted(k for k in old.keys() & actual.keys() if old[k] != actual[k]),
             'expected_changes': sorted(changes),
             'unexpected': sorted(k for k in actual.keys() | expected.keys()
                                  if actual.get(k) != expected.get(k))}
    return actual == expected, delta


def local_sdk_identity(sdk):
    name = sdk.name
    require(name.isascii() and name and not name.lower().endswith('.git') and
            all(c.isalnum() or c in '-_' for c in name), 'unsupported local checkout basename')
    return name.lower()


def local_sdk(node, sdk, field):
    # Run 002 on SwiftPM 6.4.2 (workspace schema 7) observed two names
    # for the same local identity/path: manifest name and exact checkout basename.
    # Graph name remains the manifest name; names never authorize a different path.
    require(field in ('url', 'location'), 'unexpected identity record field')
    require(node['identity'] == local_sdk_identity(sdk), 'unexpected local dependency identity')
    if field == 'url':
        require(node['name'] == 'Swift-MCP-SDK', 'unexpected manifest name')
    else:
        require(set(node) == {'identity', 'kind', 'location', 'name'} and
                node['kind'] == 'fileSystem' and node['name'] in ('Swift-MCP-SDK', sdk.name),
                'unexpected local workspace entry')
    location = Path(node[field])
    require(node[field] == str(sdk) and location.is_absolute() and
            location.resolve(strict=True) == sdk, 'unexpected local SDK location')


def self_test():
    count = 0
    def check(value):
        nonlocal count
        require(value, 'synthetic control failure')
        count += 1
    def refuses(fn):
        try:
            fn()
        except (ValueError, KeyError, TypeError, OSError):
            check(True)
        else:
            raise ValueError('negative control accepted')
    p = {'identity': 'a', 'kind': 'remoteSourceControl', 'location': 'https://example.invalid/a.git',
         'state': {'version': '1.0.0', 'revision': 'a'*40}}
    q = {'identity': 'b', 'kind': 'remoteSourceControl', 'location': 'https://example.invalid/b.git',
         'state': {'version': '1.0.0', 'revision': 'b'*40}}
    before = {'version': 3, 'pins': [p, q]}
    spec = {'pinCount': 2, 'intendedPinChanges': [{'identity': 'a', 'location': p['location'],
            'oldVersion': '1.0.0', 'oldRevision': 'a'*40, 'expectedVersion': '2.0.0', 'expectedRevision': 'c'*40}]}
    good = deepcopy(before)
    good['pins'][0]['state'] = {'version': '2.0.0', 'revision': 'c'*40}
    check(compare(before, good, spec)[0])
    check(compare(before, {'version': 3, 'originHash': 'new', 'pins': list(reversed(good['pins']))}, spec)[0])
    for bad in (before, {'version': 3, 'pins': good['pins'][:1]},
                {'version': 3, 'pins': good['pins'] + [{**q, 'identity': 'c'}]},
                {'version': 3, 'pins': [{**good['pins'][0], 'location': 'https://example.invalid/fork.git'}, q]},
                {'version': 3, 'pins': [good['pins'][0], {**q, 'state': {'version': '1.0.1', 'revision': 'd'*40}}]}):
        check(not compare(before, bad, spec)[0])
    refuses(lambda: compare(before, {'version': 3, 'pins': [p,p]}, spec))
    refuses(lambda: compare(before, good, {**spec, 'intendedPinChanges': spec['intendedPinChanges']*2}))
    with tempfile.TemporaryDirectory() as tmp:
        sdk = Path(tmp).resolve() / 'RC1-Converged-Source'; sdk.mkdir()
        g = {'identity': sdk.name.lower(), 'name': 'Swift-MCP-SDK', 'url': str(sdk), 'dependencies': []}
        w = {'identity': sdk.name.lower(), 'name': 'Swift-MCP-SDK', 'location': str(sdk), 'kind': 'fileSystem'}
        local_sdk(g, sdk, 'url'); check(True)
        local_sdk(w, sdk, 'location'); check(True)
        local_sdk({**w, 'name': sdk.name}, sdk, 'location'); check(True)
        for field, value in [('name',sdk.name.lower()), ('identity','swift-mcp-sdk'), ('location',str(sdk.parent)), ('kind','remoteSourceControl')]:
            refuses(lambda: local_sdk({**w, field: value}, sdk, 'location'))
        refuses(lambda: local_sdk({**w,'extra':True}, sdk, 'location'))
        refuses(lambda: local_sdk({**g,'name':sdk.name}, sdk, 'url'))
        refuses(lambda: local_sdk({**g,'url':str(sdk.parent)}, sdk, 'url'))
        refuses(lambda: local_sdk_identity(sdk.parent/'Bad Name'))
        # Run 001 witness shape, with only the absolute path relocated.
        witness_sdk = Path(tmp).resolve() / 'rc1-sec04b-source-001'; witness_sdk.mkdir()
        witness_ref = {'identity': witness_sdk.name, 'kind': 'fileSystem',
                       'location': str(witness_sdk), 'name': 'Swift-MCP-SDK'}
        witness_graph = {'identity': witness_sdk.name, 'name': 'Swift-MCP-SDK',
                         'url': str(witness_sdk), 'version': 'unspecified',
                         'path': str(witness_sdk), 'traits': ['default'], 'dependencies': []}
        local_sdk(witness_ref, witness_sdk, 'location'); check(True)
        local_sdk(witness_graph, witness_sdk, 'url'); check(True)
        local_sdk({**witness_ref, 'name': witness_sdk.name}, witness_sdk, 'location'); check(True)
        refuses(lambda: local_sdk({**witness_ref, 'name': 'swift-mcp-sdk'}, witness_sdk, 'location'))
        refuses(lambda: local_sdk({k:v for k,v in witness_ref.items() if k != 'name'}, witness_sdk, 'location'))
        refuses(lambda: local_sdk({**witness_ref, 'location': str(witness_sdk.parent)+'/./'+witness_sdk.name}, witness_sdk, 'location'))
        refuses(lambda: local_sdk({**witness_graph, 'identity': 'swift-mcp-sdk'}, witness_sdk, 'url'))
        refuses(lambda: local_sdk({**witness_graph, 'name': 'swift-mcp-sdk'}, witness_sdk, 'url'))
        # Run 002's two consumer representations, same identity and path.
        sdk2 = Path(tmp).resolve() / 'rc1-sec04b-source-002'; sdk2.mkdir()
        ref2 = {'identity': sdk2.name, 'kind': 'fileSystem',
                'location': str(sdk2), 'name': 'Swift-MCP-SDK'}
        graph2 = {**witness_graph, 'identity': sdk2.name, 'url': str(sdk2), 'path': str(sdk2)}
        local_sdk(ref2, sdk2, 'location'); check(True)
        local_sdk({**ref2, 'name': sdk2.name}, sdk2, 'location'); check(True)
        local_sdk(graph2, sdk2, 'url'); check(True)
        for name in ('', None, 'Swift-MCP-SDK ', sdk2.name.upper(), witness_sdk.name):
            refuses(lambda: local_sdk({**ref2, 'name': name}, sdk2, 'location'))
        basename_ref = {**ref2, 'name': sdk2.name}
        for bad in ({**basename_ref, 'identity': witness_sdk.name},
                    {**basename_ref, 'kind': 'remoteSourceControl'},
                    {**basename_ref, 'location': str(witness_sdk)},
                    {**basename_ref, 'location': str(sdk2.parent)+'/./'+sdk2.name},
                    {**basename_ref, 'extra': True},
                    {k:v for k,v in basename_ref.items() if k != 'name'}):
            refuses(lambda: local_sdk(bad, sdk2, 'location'))
        refuses(lambda: local_sdk({**graph2, 'name': sdk2.name}, sdk2, 'url'))
    print(f'SEC04_CONVERGENCE_CONTROLS={count} PASS')


if __name__ == '__main__':
    self_test()
