#!/usr/bin/env python3
"""Synthetic parser controls; these do not substitute for actual SDK graphs."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

TOOL = Path(__file__).with_name('coverage.py')


def symbol(identifier='s:a', name='f(_:)', kind='swift.func', doc=None, access='public'):
    value = {'identifier': {'precise': identifier}, 'kind': {'identifier': kind},
             'names': {'title': name}, 'accessLevel': access, 'pathComponents': ['Outer', name],
             'declarationFragments': [{'spelling': 'func f(_ x: Int) throws -> Int'}],
             'functionSignature': {'parameters': [{'name': 'x'}], 'returns': [{'spelling': 'Int'}]},
             'availability': [{'domain': 'macOS', 'introduced': {'major': 15}, 'isUnconditionallyDeprecated': True}],
             'location': {'uri': 'file:///Fixture.swift', 'position': {'line': 1, 'character': 0}}}
    if doc is not None:
        value['docComment'] = {'lines': [{'text': x} for x in doc]}
    return value


class CoverageControls(unittest.TestCase):
    def run_graph(self, symbols, *, minor=5, relations=(), extra_expected=(), object_symbols=False, module='Sample', reviews=None, inherited_symbols=None, source_root=None, dependency_root=None):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            inv = root / 'inventory.json'
            inv.write_text(json.dumps({'products': ['Sample', *extra_expected], 'source_commit': 'fixture'}))
            graph = {'metadata': {'formatVersion': {'major': 0, 'minor': minor, 'patch': 0}},
                     'module': {'name': module}, 'symbols': ({str(i): s for i, s in enumerate(symbols)} if object_symbols else symbols),
                     'relationships': list(relations)}
            (root / 'Sample.symbols.json').write_text(json.dumps(graph))
            cmd = [sys.executable, str(TOOL), str(root), '--inventory', str(inv)]
            if reviews is not None:
                review_path = root / 'reviews.json'
                review_path.write_text(json.dumps({'source_commit':'fixture', 'source_tree':'tree', 'reviews': reviews}))
                cmd += ['--source-tree', 'tree', '--reviews', str(review_path)]
            if source_root is not None:
                cmd += ['--source-root', source_root]
            if dependency_root is not None:
                cmd += ['--dependency-root', dependency_root]
            if inherited_symbols is not None:
                inherited_dir = root / 'inherited'
                inherited_dir.mkdir()
                inherited_graph = dict(graph, symbols=inherited_symbols)
                (inherited_dir / 'Sample.symbols.json').write_text(json.dumps(inherited_graph))
                cmd += ['--inherited-graph-directory', str(inherited_dir)]
            result = subprocess.run(cmd, text=True, capture_output=True)
            return result, json.loads(result.stdout) if result.returncode == 0 else None

    def test_missing_comment_and_contract_details(self):
        proc, out = self.run_graph([symbol()])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        item = out['symbols'][0]
        self.assertEqual(item['classification'], 'missing')
        self.assertIn('parameter-description-not-detected:x', item['classification_reasons'])
        self.assertIn('return-description-not-detected', item['classification_reasons'])
        self.assertIn('throws-description-not-detected', item['classification_reasons'])

    def test_comment_cannot_claim_semantic_coverage(self):
        proc, out = self.run_graph([symbol(doc=['Summary.', '- Parameter x: input', '- Returns: value', '- Throws: failure'])])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        item = out['symbols'][0]
        self.assertEqual(item['classification'], 'partial')
        self.assertEqual(item['semantic_review'], 'unreviewed')
        self.assertEqual(item['classification_reasons'], ['semantic-review-required'])

    def test_nonthrowing_void_does_not_require_returns_or_throws(self):
        s = symbol(doc=['Summary.', '- Parameters:', '  - x: input'])
        s['declarationFragments'] = [{'spelling': 'func f(_ x: Int)'}]
        s['functionSignature']['returns'] = [{'spelling': 'Void'}]
        proc, out = self.run_graph([s])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['classification_reasons'], ['semantic-review-required'])

    def test_extensions_nested_overloads_availability_and_relationships(self):
        a, b = symbol('one'), symbol('two')
        a['kind']['identifier'] = 'swift.extension'
        rel = {'kind': 'memberOf', 'source': 'two', 'target': 'one'}
        proc, out = self.run_graph([a, b], relations=[rel])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(len(out['symbols']), 2)
        self.assertEqual(out['symbols'][1]['path'][0], 'Outer')
        self.assertTrue(out['symbols'][0]['availability'][0]['isUnconditionallyDeprecated'])
        self.assertEqual(out['relationships'][0]['kind'], 'memberOf')

    def test_schema_variation_object_symbols_and_visibility(self):
        proc, out = self.run_graph([symbol(), symbol('internal', access='internal')], minor=6, object_symbols=True)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(len(out['symbols']), 1)
        self.assertEqual(out['excluded_symbols'][0]['classification'], 'not-public/not-in-scope')

    def test_source_location_and_comment_uri_normalization(self):
        value = symbol(doc=['Summary.'])
        value['docComment']['uri'] = 'file:///Fixture.swift'
        proc, out = self.run_graph([value], source_root='/')
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['location']['uri'], 'Fixture.swift')
        self.assertEqual(out['symbols'][0]['documentation']['uri'], 'Fixture.swift')

    def test_dependency_comment_uri_normalization(self):
        value = symbol(doc=['Summary.'])
        value['docComment']['uri'] = 'file:///dependencies/module/Source.swift'
        proc, out = self.run_graph([value], source_root='/source', dependency_root='/dependencies')
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['documentation']['uri'], 'module/Source.swift')
        self.assertEqual(out['symbols'][0]['documentation']['uri_kind'], 'dependency-relative')

    def test_inherited_docs_are_separate_and_sets_must_match(self):
        proc, out = self.run_graph([symbol()], inherited_symbols=[symbol(doc=['Inherited summary.'])])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        item = out['symbols'][0]
        self.assertFalse(item['comment_present'])
        self.assertTrue(item['effective_comment_present'])
        self.assertEqual(item['documentation_provenance'], 'inherited_or_synthesized')
        self.assertEqual(item['classification'], 'partial')
        proc, _ = self.run_graph([symbol()], inherited_symbols=[symbol(identifier='different')])
        self.assertNotEqual(proc.returncode, 0)

    def test_structured_only_comment_lacks_first_line_summary(self):
        proc, out = self.run_graph([symbol(doc=['- Parameters:', '  - x: input'])])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn('first-line-summary-not-detected', out['symbols'][0]['classification_reasons'])

    def test_explicit_review_overlay_and_unknown_symbol_fail_closed(self):
        review = {'module':'Sample','precise_identifier':'s:a','classification':'documented',
                  'reason':'source checked','evidence':['Fixture.swift:1']}
        proc, out = self.run_graph([symbol(doc=['Summary.'])], reviews=[review])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['classification'], 'documented')
        review['precise_identifier'] = 'unknown'
        proc, _ = self.run_graph([symbol()], reviews=[review])
        self.assertNotEqual(proc.returncode, 0)

    def test_graph_origin_review_is_distinct(self):
        review = {'module':'Sample','precise_identifier':'s:a','classification':'partial',
                  'reason':'origin checked','evidence':['origin.json'],'review_type':'graph_origin'}
        proc, out = self.run_graph([symbol(doc=['Summary.'])], reviews=[review])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['semantic_review'], 'graph_origin_reviewed_independent_review_pending')
        review['review_type'] = 'unknown'
        proc, _ = self.run_graph([symbol()], reviews=[review])
        self.assertNotEqual(proc.returncode, 0)

    def test_unknown_signature_remains_unreviewed(self):
        value = symbol(doc=['Summary.'])
        value.pop('functionSignature')
        proc, out = self.run_graph([value])
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertEqual(out['symbols'][0]['applicability']['returns'], 'unknown-no-function-signature')
        self.assertIn('function-signature-unavailable', out['symbols'][0]['classification_reasons'])

    def test_missing_product_and_mismatched_module_fail_closed(self):
        proc, _ = self.run_graph([symbol()], extra_expected=['Missing'])
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn('Missing primary product graphs', proc.stderr)
        proc, _ = self.run_graph([symbol()], module='Other')
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn('disagrees', proc.stderr)

    def test_empty_graph_fails_closed(self):
        proc, _ = self.run_graph([])
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn('No in-scope public symbols', proc.stderr)


if __name__ == '__main__':
    unittest.main()
