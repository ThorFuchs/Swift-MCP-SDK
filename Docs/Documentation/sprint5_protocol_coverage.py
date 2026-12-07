#!/usr/bin/env python3
"""Reconcile a real MCPProtocol graph, rendered pages and the Sprint 5 review model."""
import argparse
import collections
import hashlib
import json
from pathlib import Path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('graph', 'render-root', 'docs'):
        p.add_argument('--' + name, type=Path, required=True)
    args = p.parse_args()
    graph = json.loads(args.graph.read_text())
    if graph['module']['name'] != 'MCPProtocol':
        raise ValueError('unexpected module')
    historic = json.loads((args.docs / 'closure-exact-reconciliation.json').read_text())
    old = {r['precise_identifier']: r for r in historic['entries'] if r['module'] == 'MCPProtocol'}
    mappings = json.loads((args.docs / 'generated-mapping-audit.json').read_text())['symbols']
    generated = {r['precise_identifier']: r for r in mappings}
    if len(generated) != 620:
        raise ValueError('generated mapping identities are not unique')
    prior = json.loads((args.docs / 'closure-proposed-classifications.json').read_text())
    previous = {r['precise_identifier']: r['proposed_classification'] for r in prior['symbols']
                if r['module'] == 'MCPProtocol'}
    pilot = json.loads((args.docs / 'SPRINT4-evidence/pilot-coverage.json').read_text())
    for row in pilot['pilot_entries']:
        previous[row['precise_identifier']] = row['pilot_proposed']
    model = json.loads((args.docs / 'SPRINT5-schema-model-draft-155.json').read_text())
    reviewed = set(model['independently_reviewed_definitions'])
    render = {}
    for path in args.render_root.rglob('*.json'):
        item = json.loads(path.read_text())
        identifier = item.get('metadata', {}).get('externalID')
        if identifier:
            if identifier in render:
                raise ValueError('duplicate render identity ' + identifier)
            render[identifier] = (path, item)
    rows = []
    seen = set()
    for symbol in graph['symbols']:
        identifier = symbol['identifier']['precise']
        if identifier in seen or identifier not in old or identifier not in previous:
            raise ValueError('duplicate or unknown graph identity ' + identifier)
        seen.add(identifier)
        if identifier not in render:
            raise ValueError('missing rendered symbol ' + identifier)
        path, item = render[identifier]
        abstract = item.get('abstract') or []
        if not abstract:
            raise ValueError('missing rendered abstract ' + identifier)
        baseline = previous[identifier]
        if identifier in generated:
            name = generated[identifier]['schema_definition']
            if name in reviewed:
                proposed = 'documented'
                semantic = 'representative_independent_source_review_owner_acceptance_pending'
            else:
                proposed = 'partial'
                semantic = model['review_levels'][name] + '_semantic_review_pending'
            origin = 'generated_frozen_mapping'
        elif old[identifier]['origin'] == 'sdk_source_located':
            proposed = 'documented'
            semantic = 'source_and_extensions_independently_reviewed_owner_acceptance_pending'
            origin = 'sdk_source_located'
        else:
            proposed = baseline
            semantic = 'framework_or_synthesis_exception_not_approved'
            origin = old[identifier]['origin']
        rows.append({'module': 'MCPProtocol', 'precise_identifier': identifier,
                     'path': symbol['pathComponents'], 'kind': symbol['kind']['identifier'],
                     'origin': origin, 'direct_comment_present': bool(symbol.get('docComment', {}).get('lines')),
                     'presentation': 'rendered_abstract' if origin in ('sdk_source_located', 'generated_frozen_mapping') else 'inherited_placeholder',
                     'render_path': str(path.relative_to(args.render_root)),
                     'ratified_starting_classification': baseline, 'proposed_classification': proposed,
                     'semantic_review': semantic,
                     'schema_definition': generated.get(identifier, {}).get('schema_definition')})
    if seen != set(old) or seen != set(previous) or len(seen) != 764:
        raise ValueError('MCPProtocol graph does not match historical exact identity set')
    origins = collections.Counter(r['origin'] for r in rows)
    if origins['generated_frozen_mapping'] != 620 or origins['sdk_source_located'] != 124:
        raise ValueError('unexpected source/generated partition')
    print(json.dumps({'status': 'PROPOSED_REVIEW_REQUIRED_NOT_ADMITTED',
                      'source_baseline': historic['source_commit'],
                      'graph_sha256': hashlib.sha256(args.graph.read_bytes()).hexdigest(),
                      'entries': len(rows), 'origin_counts': dict(origins),
                      'starting_counts': dict(collections.Counter(r['ratified_starting_classification'] for r in rows)),
                      'proposed_counts': dict(collections.Counter(r['proposed_classification'] for r in rows)),
                      'symbols': rows}, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
