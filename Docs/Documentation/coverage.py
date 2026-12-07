#!/usr/bin/env python3
"""Build a conservative review matrix from Swift symbol graphs.

Usage: python3 coverage.py GRAPH_DIRECTORY [--inventory inventory.json]
Graphs must cover every product in the inventory. No graph extraction is done.
Comments and structural checks are NOT a semantic review or a DocC build.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote, urlparse

PUBLIC = {'public', 'open'}
CALLABLE = {'swift.func', 'swift.method', 'swift.type.method', 'swift.init',
            'swift.subscript', 'swift.type.subscript', 'swift.operator', 'swift.func.op'}


def description_names(lines):
    """Find basic DocC parameter tags; unrecognized markup stays unverified."""
    names = set()
    in_parameters = False
    for line in lines:
        text = line.strip()
        match = re.match(r'^[-*]\s+Parameters?\s*:\s*(.*)$', text, re.I)
        if match:
            in_parameters = not bool(match.group(1))
            continue
        match = re.match(r'^[-*]\s+Parameter\s+([^:\s]+)\s*:\s*(\S.*)$', text, re.I)
        if match:
            names.add(match.group(1).strip('`'))
        elif in_parameters:
            match = re.match(r'^[-*]\s+([^:\s]+)\s*:\s*(\S.*)$', text)
            if match:
                names.add(match.group(1).strip('`'))
            elif text and not text.startswith((' ', '-', '*')):
                in_parameters = False
    return names


def review(symbol):
    lines = [item.get('text', '') for item in symbol.get('docComment', {}).get('lines', [])]
    present = any(line.strip() for line in lines)
    kind = symbol['kind']['identifier']
    findings = []
    applicability = {'parameters': 'not-applicable', 'returns': 'not-applicable',
                     'throws': 'not-applicable'}
    fragments = symbol.get('declarationFragments', [])
    declaration = ''.join(part.get('spelling', '') for part in fragments)
    signature = symbol.get('functionSignature')
    if kind in CALLABLE:
        if not isinstance(signature, dict):
            applicability['parameters'] = 'unknown-no-function-signature'
            applicability['returns'] = 'unknown-no-function-signature'
            findings.append('function-signature-unavailable')
        else:
            parameters = signature.get('parameters', [])
            documented = description_names(lines)
            missing = []
            unknown = False
            for param in parameters:
                name = param.get('internalName') or param.get('name') or param.get('externalName')
                if not name or name == '_':
                    unknown = True
                elif name not in documented:
                    missing.append(name)
            applicability['parameters'] = 'unknown' if unknown else ('applicable' if parameters else 'not-applicable')
            if unknown:
                findings.append('parameter-name-unavailable')
            if missing:
                findings.append('parameter-description-not-detected:' + ','.join(missing))
            returns = signature.get('returns')
            if kind == 'swift.init':
                applicability['returns'] = 'not-applicable'
            elif returns is None:
                applicability['returns'] = 'unknown-no-return-fragments'
            else:
                result = ''.join(part.get('spelling', '') for part in returns).strip()
                applicability['returns'] = 'not-applicable' if result in ('', '()', 'Void', 'Swift.Void') else 'applicable'
                if applicability['returns'] == 'applicable' and not any(re.match(r'^\s*[-*]\s+Returns?\s*:\s*\S', line, re.I) for line in lines):
                    findings.append('return-description-not-detected')
        if not fragments:
            applicability['throws'] = 'unknown-no-declaration-fragments'
        elif re.search(r'\b(?:throws|rethrows)\b', declaration):
            applicability['throws'] = 'applicable'
            if not any(re.match(r'^\s*[-*]\s+Throws?\s*:\s*\S', line, re.I) for line in lines):
                findings.append('throws-description-not-detected')
    if not present:
        findings.insert(0, 'documentation-comment-absent')
    else:
        first = next(line.strip() for line in lines if line.strip())
        if re.match(r'^[-*]\s+(?:Parameters?|Returns?|Throws?)\s*:', first, re.I):
            findings.append('first-line-summary-not-detected')
        findings.insert(0, 'semantic-review-required')
    return present, applicability, findings


def normalize_uri_object(value, source_root, dependency_root):
    if not value:
        return value
    uri = urlparse(value.get('uri', ''))
    if uri.scheme != 'file':
        return value
    for root, kind in ((source_root, 'source-relative'), (dependency_root, 'dependency-relative')):
        if not root:
            continue
        try:
            relative = Path(unquote(uri.path)).relative_to(Path(root))
        except ValueError:
            continue
        return {**value, 'uri': relative.as_posix(), 'uri_kind': kind}
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('graph_directory', type=Path)
    parser.add_argument('--inventory', type=Path, default=Path(__file__).with_name('inventory.json'))
    parser.add_argument('--source-root', help='Original absolute source root in graph file URIs; normalize its locations to relative paths')
    parser.add_argument('--source-tree', help='Git tree identifier for the exact audited source')
    parser.add_argument('--dependency-root', help='Original checkout root for dependency doc comment URIs')
    parser.add_argument('--reviews', type=Path, help='Explicit source-review decisions for the same commit and tree')
    parser.add_argument('--inherited-graph-directory', type=Path, help='Matching graphs extracted with inherited docs enabled')
    args = parser.parse_args()
    inventory = json.loads(args.inventory.read_text(encoding='utf-8'))
    expected = set(inventory['products'])
    if not expected:
        raise ValueError('Inventory has no expected products')
    paths = sorted(args.graph_directory.glob('*.symbols.json'))
    if not paths:
        raise ValueError('No symbol graphs found; coverage cannot be reported')
    entries, relationships, inputs, seen, excluded, inherited_inputs = {}, [], [], set(), [], []
    for path in paths:
        raw = path.read_bytes()
        graph = json.loads(raw)
        version = graph.get('metadata', {}).get('formatVersion')
        if not isinstance(version, dict) or version.get('major') != 0:
            raise ValueError(f'{path.name}: unsupported or missing schema version')
        module = graph.get('module', {}).get('name')
        if not isinstance(module, str) or not module:
            raise ValueError(f'{path.name}: missing module identity')
        file_module = path.name.split('@', 1)[0].removesuffix('.symbols.json')
        if module != file_module:
            raise ValueError(f'{path.name}: graph module {module} disagrees with file identity {file_module}')
        if '@' not in path.name:
            seen.add(module)
        values = graph.get('symbols')
        if isinstance(values, dict):
            values = list(values.values())
        if not isinstance(values, list):
            raise ValueError(f'{path.name}: symbols must be an array or object')
        graph_rel = graph.get('relationships')
        if not isinstance(graph_rel, list):
            raise ValueError(f'{path.name}: relationships must be an array')
        inputs.append({'file': path.name, 'sha256': hashlib.sha256(raw).hexdigest(),
                       'module': module, 'format_version': version,
                       'generator': graph.get('metadata', {}).get('generator'),
                       'platform': graph.get('module', {}).get('platform')})
        for symbol in values:
            ident = symbol['identifier']['precise']
            access = symbol['accessLevel']
            kind = symbol['kind']['identifier']
            if access not in PUBLIC or symbol.get('spi') or symbol.get('isSPI') or module not in expected:
                excluded.append({'module': module, 'precise_identifier': ident, 'kind': kind,
                                 'access_level': access, 'classification': 'not-public/not-in-scope',
                                 'reason': ('non-product-module' if module not in expected else
                                            'spi' if symbol.get('spi') or symbol.get('isSPI') else
                                            'non-public-access')})
                continue
            present, applicability, findings = review(symbol)
            location = normalize_uri_object(symbol.get('location'), args.source_root, args.dependency_root)
            record = {'module': module, 'precise_identifier': ident, 'kind': kind,
                      'access_level': access, 'name': symbol['names']['title'],
                      'path': symbol.get('pathComponents', []),
                      'declaration_fragments': symbol.get('declarationFragments', []),
                      'location': location, 'availability': symbol.get('availability', []),
                      'documentation': normalize_uri_object(symbol.get('docComment'), args.source_root, args.dependency_root),
                      'function_signature': symbol.get('functionSignature'),
                      'comment_present': present, 'effective_comment_present': present,
                      'documentation_provenance': 'direct_or_emitted' if present else 'none',
                      'applicability': applicability,
                      'classification': 'partial' if present else 'missing',
                      'classification_reasons': findings, 'semantic_review': 'unreviewed'}
            key = (module, ident)
            old = entries.get(key)
            if old is not None and old != record:
                raise ValueError(f'Conflicting duplicate symbol {module}: {ident}')
            entries[key] = record
        for rel in graph_rel:
            if not all(isinstance(rel.get(k), str) and rel[k] for k in ('kind', 'source', 'target')):
                raise ValueError(f'{path.name}: malformed relationship')
            relationships.append({'module': module, **rel})
    missing = expected - seen
    if missing:
        raise ValueError('Missing primary product graphs: ' + ', '.join(sorted(missing)))
    if not entries:
        raise ValueError('No in-scope public symbols in provided graphs')
    empty = expected - {module for module, _ in entries}
    if empty:
        raise ValueError('No public symbols in product graphs: ' + ', '.join(sorted(empty)))
    if args.inherited_graph_directory:
        inherited = {}
        for path in sorted(args.inherited_graph_directory.glob('*.symbols.json')):
            raw = path.read_bytes()
            graph = json.loads(raw)
            module = graph['module']['name']
            inherited_inputs.append({'file': path.name, 'sha256': hashlib.sha256(raw).hexdigest(),
                                     'module': module, 'format_version': graph.get('metadata', {}).get('formatVersion'),
                                     'generator': graph.get('metadata', {}).get('generator')})
            file_module = path.name.split('@', 1)[0].removesuffix('.symbols.json')
            if module != file_module or graph.get('metadata', {}).get('formatVersion', {}).get('major') != 0:
                raise ValueError('inherited graph identity or schema mismatch: ' + path.name)
            symbols = graph['symbols']
            if isinstance(symbols, dict): symbols = list(symbols.values())
            if not isinstance(symbols, list): raise ValueError('invalid inherited symbols: ' + path.name)
            for symbol in symbols:
                key = (module, symbol['identifier']['precise'])
                if symbol['accessLevel'] not in PUBLIC or symbol.get('spi') or symbol.get('isSPI') or module not in expected: continue
                if key in inherited: raise ValueError('duplicate inherited symbol: ' + str(key))
                inherited[key] = symbol
        if set(inherited) != set(entries):
            raise ValueError('inherited graph symbol set differs from original graphs')
        for key, symbol in inherited.items():
            lines = symbol.get('docComment', {}).get('lines', [])
            if not entries[key]['comment_present'] and any(x.get('text', '').strip() for x in lines):
                entries[key]['inherited_documentation'] = normalize_uri_object(symbol['docComment'], args.source_root, args.dependency_root)
                entries[key]['effective_comment_present'] = True
                entries[key]['documentation_provenance'] = 'inherited_or_synthesized'
                entries[key]['classification'] = 'partial'
                entries[key]['classification_reasons'] = ['inherited-documentation-review-required']
    if args.reviews:
        review_set = json.loads(args.reviews.read_text(encoding='utf-8'))
        if review_set.get('source_commit') != inventory.get('source_commit') or review_set.get('source_tree') != args.source_tree:
            raise ValueError('review source identity does not match graph audit')
        seen_reviews = set()
        for item in review_set['reviews']:
            key = (item['module'], item['precise_identifier'])
            if key in seen_reviews or key not in entries:
                raise ValueError('duplicate or unknown reviewed symbol: ' + str(key))
            if item.get('classification') not in ('documented', 'partial', 'missing', 'contradictory') or not item.get('evidence') or not item.get('reason'):
                raise ValueError('review missing classification, evidence, or reason: ' + str(key))
            seen_reviews.add(key)
            review_type = item.get('review_type', 'source')
            if review_type not in ('source', 'graph_origin'):
                raise ValueError('unsupported review type: ' + str(review_type))
            entries[key]['classification'] = item['classification']
            entries[key]['classification_reasons'] = [item['reason']]
            entries[key]['semantic_review'] = review_type + '_reviewed_independent_review_pending'
            entries[key]['review_evidence'] = item['evidence']
    relevant = sorted((r for r in relationships if (r['module'], r['source']) in entries or
                       (r['module'], r['target']) in entries),
                      key=lambda x: (x['module'], x['kind'], x['source'], x['target']))
    counts = collections.Counter((v['module'], v['kind'], v['classification']) for v in entries.values())
    output = {'status': 'PARTIAL_SEMANTIC_REVIEW' if args.reviews else 'PROVISIONAL_NOT_SEMANTICALLY_REVIEWED',
              'source_commit': inventory.get('source_commit'), 'source_tree': args.source_tree,
              'expected_products': sorted(expected), 'inputs': inputs, 'inherited_inputs': inherited_inputs,
              'limitations': ['Comments and markup heuristics are not semantic review.',
                              'No SPI symbols should be included in the extraction.',
                              'Inherited or synthesized comments require semantic review in the destination context.',
                              'Missing return/parameter/throws tags are heuristic, not errors.',
                              'A host-specific graph does not establish other platform coverage.'],
              'counts': [{'module': m, 'kind': k, 'classification': c, 'count': n}
                         for (m, k, c), n in sorted(counts.items())],
              'relationships': relevant,
              'excluded_symbols': sorted(excluded, key=lambda x: (x['module'], x['precise_identifier'])),
              'symbols': sorted(entries.values(), key=lambda x: (x['module'], x['precise_identifier']))}
    json.dump(output, sys.stdout, indent=2, ensure_ascii=False)
    print()


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError) as exc:
        raise SystemExit(f'Coverage failed closed: {exc}')
