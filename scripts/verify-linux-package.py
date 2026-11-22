#!/usr/bin/env python3
"""Check the extracted package, including every ELF's dynamic dependencies."""
import json
from pathlib import Path
import re
import subprocess
import sys


def verify(root):
    root = root.resolve()
    private = root / 'usr/lib/qdownloadmanager'
    binaries = private / 'bin'
    required = [
        binaries / 'qdownloadmanager', binaries / 'qdm-native-host', binaries / 'qt.conf',
        binaries / 'extension/manifest.json', binaries / 'extension/identity.json',
        private / 'plugins/platforms/libqxcb.so', private / 'plugins/platforms/libqoffscreen.so',
        private / 'qml/QtQuick/qmldir', private / 'qml/QtQuick/Controls/qmldir',
        root / 'usr/bin/qdownloadmanager',
        root / 'usr/share/applications/cc.qdownloadmanager.app.desktop',
        root / 'usr/share/icons/hicolor/128x128/apps/qdownloadmanager.png',
        root / 'usr/share/doc/qdownloadmanager/LICENSE',
    ]
    for path in required:
        if not path.is_file():
            raise RuntimeError(f'Missing packaged file: {path.relative_to(root)}')
    manifest = json.loads((binaries / 'extension/manifest.json').read_text())
    for path in [manifest['background']['service_worker'], manifest['action']['default_popup'], manifest['options_page']]:
        if not (binaries / 'extension' / path).is_file():
            raise RuntimeError(f'Missing extension resource: {path}')
    count = 0
    for path in private.rglob('*'):
        if not path.is_file() or path.is_symlink():
            continue
        with path.open('rb') as file:
            if file.read(4) != b'\x7fELF':
                continue
        count += 1
        result = subprocess.run(['ldd', str(path)], text=True, capture_output=True)
        if result.returncode or 'not found' in result.stdout:
            raise RuntimeError(f'Unresolved runtime dependencies for {path}:\n{result.stdout}{result.stderr}')
        for dependency in result.stdout.splitlines():
            match = re.match(r'\s*(libQt6\S+)\s+=>\s+(.+?)\s+\(0x[0-9a-fA-F]+\)', dependency)
            if match and not Path(match[2]).resolve().is_relative_to(private):
                raise RuntimeError(f'{path.name} uses Qt outside the package: {dependency.strip()}')
    if count < 3:
        raise RuntimeError('The package does not contain executables and shared runtime libraries.')
    print(f'PASS: package layout and {count} ELF files; Qt dependencies resolve inside the package')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('Usage: verify-linux-package.py EXTRACTED_PACKAGE_DIRECTORY')
    try:
        verify(Path(sys.argv[1]))
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(str(error))
