# SPDX-License-Identifier: AGPL-3.0-only
import tempfile
from pathlib import Path
import unittest
import zipfile

from verify_distribution import inspect, local_paths, members


class ReleaseChecks(unittest.TestCase):
    def test_release_and_debug_strings(self):
        patterns = local_paths(['X:/test-workspace'])
        for value in [r'x:\TEST-workspace\cache\lib.rs', 'file:///X:/test-workspace/main.dart']:
            for encoding in ('utf8', 'utf-16le', 'utf-16be'):
                self.assertIn('private directory', inspect(value.encode(encoding), patterns))
        self.assertEqual(inspect(b'package:chrowen_generated/dart_plugin_registrant.dart', patterns), set())
        self.assertIn('local Dart registrant', inspect(
            b'file:///X:/project/.dart_tool/flutter_build/dart_plugin_registrant.dart', patterns))

    def test_walk_payloads(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for ext in ('zip', 'apk'):
                path = root / ('archive.' + ext)
                with zipfile.ZipFile(path, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
                    archive.writestr('bin/plugin', b'payload')
                self.assertEqual(list(members(path)), [('bin/plugin', b'payload')])
            with self.assertRaises(ValueError):
                list(members(root / 'setup.exe'))
            self.assertEqual(len(list(members(root))), 2)


if __name__ == '__main__':
    unittest.main()
