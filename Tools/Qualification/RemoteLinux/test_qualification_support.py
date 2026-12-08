# SPDX-License-Identifier: Apache-2.0
import copy
import os
from pathlib import Path
import sys
import tempfile
import unittest

from qualification_support import children, enable_subreaper, execute_owned, workspace_checkouts


class OwnershipTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        enable_subreaper()

    def run_child(self, code, *, free=lambda: 100, timeout=2, cancelled=lambda: False):
        with tempfile.TemporaryFile() as output:
            result = execute_owned([sys.executable, "-c", code], env=os.environ.copy(),
                                   stdout=output, stderr=output, free_bytes=free,
                                   minimum=4, timeout=timeout, cancelled=cancelled,
                                   interval=0.02, grace=0.15, hard=2)
        self.assertEqual(children(), [])
        return result

    def test_normal_exit(self):
        result = self.run_child("pass")
        self.assertEqual((result['exit'], result['reason'], result['cleanup']),
                         (0, 'completed', 'JOINED'))

    def test_nonzero_exit(self):
        result = self.run_child("raise SystemExit(7)")
        self.assertEqual((result['exit'], result['reason']), (7, 'completed'))

    def test_timeout(self):
        result = self.run_child("import time; time.sleep(30)", timeout=0.1)
        self.assertEqual((result['reason'], result['cleanup']), ('timeout', 'JOINED'))

    def test_orphan_in_new_session(self):
        code = "import subprocess,sys; subprocess.Popen([sys.executable,'-c','import time; time.sleep(30)'], start_new_session=True)"
        result = self.run_child(code)
        self.assertEqual((result['exit'], result['reason'], result['cleanup']),
                         (0, 'descendants_outlived', 'JOINED'))

    def test_disk_guard(self):
        samples = iter([100, 100, 3])
        result = self.run_child("import time; time.sleep(30)", free=lambda: next(samples, 3))
        self.assertEqual((result['reason'], result['cleanup']), ('disk_guard', 'JOINED'))

    def test_cancel_before_start(self):
        result = self.run_child("raise SystemExit(99)", cancelled=lambda: True)
        self.assertEqual((result['exit'], result['reason'], result['cleanup']),
                         (None, 'interrupted', 'NOT_STARTED'))


class WorkspaceTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.expected = {}
        self.state = {'object': {'dependencies': []}}
        for name in ('one', 'two'):
            (self.root / name).mkdir()
            pin = {'identity': name, 'kind': 'remoteSourceControl', 'location': 'https://example.invalid/' + name,
                   'state': {'revision': name * 10, 'version': '1.0.0'}}
            self.expected[name] = pin
            self.state['object']['dependencies'].append({
                'packageRef': {k: pin[k] for k in ('identity', 'kind', 'location')},
                'state': {'checkoutState': copy.deepcopy(pin['state'])}, 'subpath': name})

    def test_exact_inventory(self):
        self.assertEqual(set(workspace_checkouts(self.expected, self.state, self.root)), set(self.expected))

    def test_wrong_location(self):
        self.state['object']['dependencies'][0]['packageRef']['location'] = 'https://example.invalid/other'
        with self.assertRaises(RuntimeError):
            workspace_checkouts(self.expected, self.state, self.root)

    def test_wrong_version(self):
        self.state['object']['dependencies'][0]['state']['checkoutState']['version'] = '2.0.0'
        with self.assertRaises(RuntimeError):
            workspace_checkouts(self.expected, self.state, self.root)

    def test_duplicate_identity(self):
        self.state['object']['dependencies'].append(self.state['object']['dependencies'][0])
        with self.assertRaises(RuntimeError):
            workspace_checkouts(self.expected, self.state, self.root)

    def test_duplicate_directory(self):
        self.state['object']['dependencies'][1]['subpath'] = 'one'
        with self.assertRaises(RuntimeError):
            workspace_checkouts(self.expected, self.state, self.root)


if __name__ == '__main__':
    unittest.main()
