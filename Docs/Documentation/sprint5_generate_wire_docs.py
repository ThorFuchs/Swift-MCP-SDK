#!/usr/bin/env python3
"""Generate provisional DocC extensions from a source-backed schema model."""
import argparse
import hashlib
import json
from pathlib import Path


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f'duplicate JSON key: {key}')
        result[key] = value
    return result


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique_object)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ('model', 'schema', 'mapping', 'graph', 'output'):
        parser.add_argument('--' + option, type=Path, required=True)
    parser.add_argument('--require-all', action='store_true',
                        help='require all 155 frozen definitions and 620 mapped symbols')
    args = parser.parse_args()
    raw_schema = args.schema.read_bytes()
    schema, model, mapping, graph = (read_json(p) for p in (args.schema, args.model, args.mapping, args.graph))
    digest = hashlib.sha256(raw_schema).hexdigest()
    if digest != model['schema_sha256'] or digest != mapping['schema_sha256']:
        raise ValueError('frozen schema identity mismatch')
    names = model['definitions']
    caveats = model.get('caveats', {})
    reviewed = set(model.get('independently_reviewed_definitions', []))
    if reviewed - set(names):
        raise ValueError('reviewed definition not present in model')
    if not names or set(names) - set(schema['$defs']) or set(caveats) - set(names):
        raise ValueError('unknown or empty model definition set')
    if args.require_all and (len(schema['$defs']) != 155 or set(names) != set(schema['$defs'])
                             or len(mapping['symbols']) != 620):
        raise ValueError('complete definition or mapping set is missing')
    if graph['module']['name'] != 'MCPProtocol':
        raise ValueError('unexpected graph module')
    graph_digest = hashlib.sha256(args.graph.read_bytes()).hexdigest()
    graph_rows = {}
    for row in graph['symbols']:
        key = tuple(row['pathComponents'])
        if key in graph_rows:
            raise ValueError(f'duplicate graph path: {key}')
        graph_rows[key] = row
    pages = {}
    for name, description in sorted(names.items()):
        if not isinstance(description, str) or not description.strip() or '\n' in description:
            raise ValueError(f'invalid canonical summary: {name}')
        caveat = caveats.get(name, '')
        if not isinstance(caveat, str) or '\n' in caveat:
            raise ValueError(f'invalid caveat: {name}')
        definition_bytes = json.dumps(schema['$defs'][name], sort_keys=True, ensure_ascii=False,
                                      separators=(',', ':')).encode()
        definition_digest = hashlib.sha256(definition_bytes).hexdigest()
        paths = {('FrozenWireDefinition', name): 'swift.enum.case',
                 ('WireShapes', name): 'swift.enum',
                 ('WireShapes', name, 'definition'): 'swift.type.property',
                 ('MCPWire', name): 'swift.typealias'}
        rows = [r for r in mapping['symbols'] if r['schema_definition'] == name]
        if len(rows) != 4 or {tuple(r['path']) for r in rows} != set(paths):
            raise ValueError(f'incomplete or duplicated mapping: {name}')
        for row in rows:
            path = tuple(row['path'])
            graph_row = graph_rows.get(path)
            if (row['module'] != 'MCPProtocol' or row['kind'] != paths[path]
                    or row['canonical_definition_sha256'] != definition_digest
                    or not graph_row or graph_row['kind']['identifier'] != paths[path]
                    or graph_row['identifier']['precise'] != row['precise_identifier']
                    or graph_row['accessLevel'] not in ('public', 'open')):
                raise ValueError(f'graph, kind or schema mismatch: {path}')
        target = 'MCPProtocol/FrozenWireDefinition/' + name
        text = f'# ``{target}``\n\n{description}\n\n'
        if name not in reviewed:
            text += '> Note: This schema-derived description remains under semantic review.\n\n'
        if caveat:
            text += caveat + '\n\n'
        text += ('This selects a frozen schema definition. The SDK can compose '
                 'applicable normative overlays when preparing a validation root. '
                 'Schema validation is distinct from transport, authorization and application semantics.\n')
        pages['definition-' + name + '.md'] = text
        pages['shape-' + name + '.md'] = (
            f'# ``MCPProtocol/WireShapes/{name}``\n\n'
            f'A shape marker selecting ``{target}`` for a typed wire projection.\n')
        pages['shape-definition-' + name + '.md'] = (
            f'# ``MCPProtocol/WireShapes/{name}/definition``\n\n'
            f'The frozen definition selected by this shape marker: ``{target}``.\n')
        pages['alias-' + name + '.md'] = (
            f'# ``MCPProtocol/MCPWire/{name}``\n\n'
            f'A ``MCPProtocol/WireProjection`` tagged with ``MCPProtocol/WireShapes/{name}``. '
            f'A matching plan checks ``{target}`` and any applicable SDK overlays when creating it.\n')
    args.output.mkdir(parents=True, exist_ok=False)
    for filename, content in pages.items():
        (args.output / filename).write_text(content, encoding='utf-8')
    print(json.dumps({'schema_sha256': digest, 'graph_sha256': graph_digest, 'definitions': len(names),
                      'symbol_extensions': len(pages), 'independently_reviewed_definitions': len(reviewed), 'status': model['status']}, sort_keys=True))


if __name__ == '__main__':
    main()
