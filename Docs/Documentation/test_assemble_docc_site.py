#!/usr/bin/env python3
"""Focused tests for the publication assembly's fail-closed input checks."""
import importlib.util
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name('assemble_docc_site.py')
spec = importlib.util.spec_from_file_location('assemble_docc_site', SCRIPT)
assembly = importlib.util.module_from_spec(spec)
spec.loader.exec_module(assembly)


class AssemblyTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='docc-assembly-test-')
        self.root = pathlib.Path(self.temp.name)
        self.archive = self.root / 'archive.doccarchive'
        (self.archive / 'documentation').mkdir(parents=True)
        (self.archive / 'index.html').write_text('original shell')
        (self.archive / 'documentation' / 'index.html').write_text('canonical entry')
        (self.archive / 'favicon.svg').write_text('<svg/>')

    def tearDown(self):
        self.temp.cleanup()

    def test_entry_and_source_conservation(self):
        output = self.root / 'output'
        subprocess.run([sys.executable, str(SCRIPT), '--archive', str(self.archive),
                        '--output', str(output)], check=True, capture_output=True)
        entry = (output / 'index.html').read_text()
        self.assertIn('url=./documentation/', entry)
        self.assertIn('href="./documentation/"', entry)
        self.assertIn('href="./favicon.svg"', entry)
        self.assertEqual((self.archive / 'index.html').read_text(), 'original shell')
        self.assertEqual((output / 'docc-original-root.html').read_text(), 'original shell')
        self.assertEqual((output / 'documentation' / 'index.html').read_text(), 'canonical entry')

    def test_symlink_is_rejected(self):
        (self.archive / 'escape').symlink_to(self.root)
        with self.assertRaisesRegex(ValueError, 'symbolic link'):
            assembly.validate_archive(self.archive)

    def test_private_source_and_local_path_are_rejected(self):
        source = self.archive / 'Example.swift'
        source.write_text('source')
        with self.assertRaisesRegex(ValueError, 'private-source'):
            assembly.validate_archive(self.archive)
        source.unlink()
        (self.archive / 'asset.json').write_text('{"path":"/Users/example/private"}')
        with self.assertRaisesRegex(ValueError, 'local-path'):
            assembly.validate_archive(self.archive)

    def test_nested_output_is_rejected_before_copy(self):
        output = self.archive / 'nested'
        result = subprocess.run([sys.executable, str(SCRIPT), '--archive', str(self.archive),
                                 '--output', str(output)], capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(output.exists())


if __name__ == '__main__':
    unittest.main()
