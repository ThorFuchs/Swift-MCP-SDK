#!/usr/bin/env python3
"""Exercise schema-extension identity and no-partial-output safeguards."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).with_name('sprint5_generate_wire_docs.py')


class GeneratorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='docc-schema-test-')
        self.root = Path(self.temp.name)
        self.schema = {'$defs': {'Example': {'type': 'string'}}}
        raw = json.dumps(self.schema).encode()
        (self.root / 'schema.json').write_bytes(raw)
        digest = hashlib.sha256(raw).hexdigest()
        part = self.schema['$defs']['Example']
        definition_digest = hashlib.sha256(json.dumps(part, sort_keys=True, ensure_ascii=False,
                                                       separators=(',', ':')).encode()).hexdigest()
        paths = [(['FrozenWireDefinition', 'Example'], 'swift.enum.case'),
                 (['WireShapes', 'Example'], 'swift.enum'),
                 (['WireShapes', 'Example', 'definition'], 'swift.type.property'),
                 (['MCPWire', 'Example'], 'swift.typealias')]
        mapping, symbols = [], []
        for index, (path, kind) in enumerate(paths):
            identifier = 'example-id-' + str(index)
            mapping.append({'module': 'MCPProtocol', 'path': path, 'kind': kind,
                            'schema_definition': 'Example', 'precise_identifier': identifier,
                            'canonical_definition_sha256': definition_digest})
            symbols.append({'pathComponents': path, 'kind': {'identifier': kind},
                            'identifier': {'precise': identifier}, 'accessLevel': 'public'})
        self.write('model.json', {'schema_sha256': digest, 'status': 'REVIEW_REQUIRED',
                                  'definitions': {'Example': 'An example schema shape.'}})
        self.write('mapping.json', {'schema_sha256': digest, 'symbols': mapping})
        self.write('graph.json', {'module': {'name': 'MCPProtocol'}, 'symbols': symbols})

    def tearDown(self):
        self.temp.cleanup()

    def write(self, name, value):
        (self.root / name).write_text(json.dumps(value))

    def run_generator(self, extra=()):
        return subprocess.run([sys.executable, str(SCRIPT), '--schema', str(self.root / 'schema.json'),
                               '--model', str(self.root / 'model.json'), '--mapping', str(self.root / 'mapping.json'),
                               '--graph', str(self.root / 'graph.json'), '--output', str(self.root / 'out'), *extra],
                              capture_output=True)

    def test_valid_mapping_writes_four_provisional_extensions(self):
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(list((self.root / 'out').glob('*.md'))), 4)
        self.assertIn('under semantic review', (self.root / 'out' / 'definition-Example.md').read_text())

    def test_reviewed_details_and_schema_fields_are_rendered(self):
        schema = {'$defs': {'Example': {'type': 'object', 'properties': {'optional': {'type': 'string'}, 'required': {'type': 'string'}}, 'required': ['required']}}}
        raw = json.dumps(schema).encode()
        (self.root / 'schema.json').write_bytes(raw)
        digest = hashlib.sha256(raw).hexdigest()
        definition_digest = hashlib.sha256(json.dumps(schema['$defs']['Example'], sort_keys=True, ensure_ascii=False, separators=(',', ':')).encode()).hexdigest()
        mapping = json.loads((self.root / 'mapping.json').read_text())
        mapping['schema_sha256'] = digest
        for row in mapping['symbols']:
            row['canonical_definition_sha256'] = definition_digest
        self.write('mapping.json', mapping)
        self.write('model.json', {'schema_sha256': digest, 'status': 'REVIEW_REQUIRED', 'definitions': {'Example': 'An example.'}, 'details': {'Example': 'A reviewed detail.'}, 'include_schema_fields_for': ['Example']})
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        page = (self.root / 'out' / 'definition-Example.md').read_text()
        self.assertIn('A reviewed detail.', page)
        self.assertIn('Frozen schema required members: `required`.', page)
        self.assertIn('optional in the frozen schema: `optional`.', page)
        self.assertIn('under semantic review', page)

    def test_unknown_detail_or_duplicate_field_inventory_fails_closed(self):
        model = json.loads((self.root / 'model.json').read_text())
        model['details'] = {'Unknown': 'not permitted'}
        self.write('model.json', model)
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())
        model['details'] = {}
        model['include_schema_fields_for'] = ['Example', 'Example']
        self.write('model.json', model)
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())

    def test_missing_mapping_fails_before_output(self):
        data = json.loads((self.root / 'mapping.json').read_text())
        data['symbols'].pop()
        self.write('mapping.json', data)
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())

    def test_wrong_graph_module_or_identifier_fails_before_output(self):
        data = json.loads((self.root / 'graph.json').read_text())
        data['module']['name'] = 'Other'
        self.write('graph.json', data)
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())
        data['module']['name'] = 'MCPProtocol'
        data['symbols'][0]['identifier']['precise'] = 'wrong-id'
        self.write('graph.json', data)
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())

    def test_full_set_mode_rejects_representative_fixture(self):
        self.assertNotEqual(self.run_generator(('--require-all',)).returncode, 0)
        self.assertFalse((self.root / 'out').exists())

    def test_changed_schema_or_duplicate_json_key_fails_before_output(self):
        (self.root / 'schema.json').write_text('{"$defs":{"Example":{"type":"number"}}}')
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())
        (self.root / 'model.json').write_text('{"definitions":{},"definitions":{}}')
        self.assertNotEqual(self.run_generator().returncode, 0)
        self.assertFalse((self.root / 'out').exists())


if __name__ == '__main__':
    unittest.main()
