"""Exercise packaging input/failure handling without needing a Linux Qt SDK."""
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/build-deb.sh'
spec = importlib.util.spec_from_file_location('package_verifier', ROOT / 'scripts/verify-linux-package.py')
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)

REQUIRED = [
    'usr/lib/qdownloadmanager/bin/qdownloadmanager', 'usr/lib/qdownloadmanager/bin/qdm-native-host',
    'usr/lib/qdownloadmanager/bin/qt.conf', 'usr/lib/qdownloadmanager/bin/extension/identity.json',
    'usr/lib/qdownloadmanager/plugins/platforms/libqxcb.so',
    'usr/lib/qdownloadmanager/plugins/platforms/libqoffscreen.so',
    'usr/lib/qdownloadmanager/qml/QtQuick/qmldir', 'usr/lib/qdownloadmanager/qml/QtQuick/Controls/qmldir',
    'usr/bin/qdownloadmanager', 'usr/share/applications/cc.qdownloadmanager.app.desktop',
    'usr/share/icons/hicolor/128x128/apps/qdownloadmanager.png', 'usr/share/doc/qdownloadmanager/LICENSE',
]


def fixture(root):
    for name in REQUIRED:
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b'\x7fELFfixture' if name.endswith(('.so', '/qdm-native-host', '/bin/qdownloadmanager')) else b'fixture')
    extension = root / 'usr/lib/qdownloadmanager/bin/extension'
    shutil.copytree(ROOT / 'extension', extension, dirs_exist_ok=True)


class VerifierTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        fixture(self.root)

    def run_with_dependencies(self, text):
        with patch.object(verifier.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, text, '')):
            verifier.verify(self.root)

    def test_accepts_private_qt(self):
        self.run_with_dependencies(f'libQt6Core.so.6 => {self.root}/usr/lib/qdownloadmanager/lib/libQt6Core.so.6 (0x0)')

    def test_rejects_build_machine_qt(self):
        with self.assertRaisesRegex(RuntimeError, 'outside the package'):
            self.run_with_dependencies('libQt6Core.so.6 => /opt/Qt/lib/libQt6Core.so.6 (0x0)')

    def test_rejects_missing_library(self):
        with self.assertRaisesRegex(RuntimeError, 'Unresolved runtime'):
            self.run_with_dependencies('libxcb-cursor.so.0 => not found')

    def test_requires_platform_plugin(self):
        (self.root / 'usr/lib/qdownloadmanager/plugins/platforms/libqxcb.so').unlink()
        with self.assertRaisesRegex(RuntimeError, 'Missing packaged file'):
            self.run_with_dependencies('')


@unittest.skipIf(os.geteuid() == 0, 'The packaging entrypoint deliberately refuses root')
class EntrypointTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='qdm-package-test-')
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.tools = self.base / 'tools'; self.tools.mkdir()
        self.qt = self.base / 'Qt kit with spaces'
        (self.qt / 'lib/cmake/Qt6').mkdir(parents=True)
        (self.qt / 'lib/cmake/Qt6/Qt6Config.cmake').touch()
        (self.qt / 'bin').mkdir()
        self.executable(self.qt / 'bin/qtpaths', '#!/bin/sh\necho 6.10.2\n')
        self.env = {**os.environ, 'PATH': str(self.tools) + ':' + os.environ['PATH'], 'QDM_TEST_LOG': str(self.base / 'commands.jsonl')}
        # Only external build tools are substituted; argument handling and the
        # package verifier run unchanged. This is not a real Linux packaging test.
        dispatcher = '''#!/usr/bin/env python3
import json, os, pathlib, shutil, sys
name = pathlib.Path(sys.argv[0]).name
args = sys.argv[1:]
with open(os.environ['QDM_TEST_LOG'], 'a') as f: f.write(json.dumps([name, args]) + '\\n')
if name == 'uname': print('Linux')
elif name == 'nproc': print('2')
elif name == 'dpkg':
    if args[0] == '--print-architecture': print('amd64')
    else: sys.exit(0 if tuple(map(int,args[1].split('.'))) >= (6,9,0) else 1)
elif name == 'cpack':
    if os.environ.get('QDM_TEST_CPACK_FAIL'): sys.exit(7)
    out = pathlib.Path(args[args.index('-B')+1]); (out / 'qdownloadmanager_0.4.1-1_amd64.deb').write_text('fixture')
elif name == 'dpkg-deb': shutil.copytree(os.environ['QDM_TEST_PAYLOAD'], args[-1])
'''
        for tool in ['uname', 'nproc', 'dpkg', 'cmake', 'cpack', 'dpkg-deb', 'ninja', 'c++', 'dpkg-shlibdeps', 'readelf', 'ldd', 'file', 'patchelf']:
            self.executable(self.tools / tool, dispatcher)
        self.payload = self.base / 'payload'; self.payload.mkdir(); fixture(self.payload)
        self.env['QDM_TEST_PAYLOAD'] = str(self.payload)

    def executable(self, path, text):
        path.write_text(text); path.chmod(0o755)

    def invoke(self, *args, input=None):
        result = subprocess.run(['bash', str(SCRIPT), '--output-dir', str(self.base / 'output folder'), *args],
                                input=input, text=True, capture_output=True, env=self.env)
        found = re.search(r'Build directory: (.+)', result.stdout)
        if found:
            path = Path(found[1])
            self.assertEqual(path.parent, ROOT / 'build/deb')
            self.addCleanup(shutil.rmtree, path)
        return result

    def test_prompt_and_path_with_spaces(self):
        result = self.invoke('--skip-smoke-test', input=str(self.qt) + '\n')
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('Qt Linux kit directory', result.stderr)
        self.assertTrue((self.base / 'output folder/qdownloadmanager_0.4.1-1_amd64.deb').is_file())
        calls = [json.loads(line) for line in (self.base / 'commands.jsonl').read_text().splitlines()]
        configure = next(args for name, args in calls if name == 'cmake' and '-S' in args)
        self.assertIn('-DCMAKE_PREFIX_PATH=' + str(self.qt.resolve()), configure)
        self.assertIn('-DQt6_DIR=' + str((self.qt / 'lib/cmake/Qt6').resolve()), configure)

    def test_wrong_platform(self):
        self.executable(self.tools / 'uname', '#!/bin/sh\necho Darwin\n')
        result = self.invoke('--qt-prefix', str(self.qt))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Build the .deb on Linux', result.stderr)

    def test_rejects_old_qt(self):
        self.executable(self.qt / 'bin/qtpaths', '#!/bin/sh\necho 6.8.3\n')
        result = self.invoke('--qt-prefix', str(self.qt))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Qt 6.9+ is required', result.stderr)

    def test_no_input_fails_without_hanging(self):
        result = self.invoke(input='')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('No Qt path received', result.stderr)

    def test_cpack_failure_does_not_publish_artifact(self):
        self.env['QDM_TEST_CPACK_FAIL'] = '1'
        result = self.invoke('--qt-prefix', str(self.qt), '--skip-smoke-test')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Build failed', result.stderr)
        self.assertEqual(list((self.base / 'output folder').glob('*.deb')), [])


if __name__ == '__main__':
    unittest.main()
