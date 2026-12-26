# SPDX-License-Identifier: AGPL-3.0-only
"""Check release contents for local paths. Takes ZIP, APK or unpacked directories.

Use a trusted unpacker for the installer and pass its extracted directory, not
the EXE stub. This inspects strings, not encrypted or nested containers.
"""
import argparse
from pathlib import Path
import re
import sys
import zipfile


def local_paths(prefixes):
    # C/C++ source locations may use backslashes. Dart also embeds file URIs.
    patterns = [
        ('user profile', rb'[a-z]:/users/[^/\0\s]{1,80}/(?:appdata|desktop|downloads|documents|\.cargo|\.rustup)/'),
        ('build tree', rb'/\.local/oss-(?:android|win|flutter|clean)[^/\s\0]{0,20}/'),
        ('local Dart registrant', rb'file:///(?:[a-z]:/|home/|users/)[^\r\n\0]{1,400}/dart_plugin_registrant\.dart'),
    ]
    for prefix in prefixes:
        path = prefix.lower().replace('\\', '/').rstrip('/')
        if not path:
            raise ValueError('empty --forbid path')
        patterns.append(('private directory', re.escape(path.encode('utf-8'))))
    return [(key, re.compile(value)) for key, value in patterns]


def inspect(raw, patterns):
    # Removing zero bytes also catches UTF-16LE/BE paths containing ASCII.
    clean = raw.lower().replace(b'\x00', b'').replace(b'\\', b'/')
    return {key for key, pattern in patterns if pattern.search(clean)}


def members(source):
    if source.is_dir():
        for path in sorted(source.rglob('*')):
            if path.is_symlink():
                raise ValueError('symlink in release directory')
            if path.is_file():
                yield path.relative_to(source).as_posix(), path.read_bytes()
    elif source.suffix.lower() in ('.apk', '.zip'):
        with zipfile.ZipFile(source) as archive:
            for info in archive.infolist():
                if not info.is_dir():
                    yield info.filename, archive.read(info)
    else:
        raise ValueError('expected APK, ZIP or an unpacked directory')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('artifacts', nargs='+', type=Path)
    parser.add_argument('--forbid', action='append', default=[], help='additional local path prefix')
    args = parser.parse_args()
    patterns = local_paths(args.forbid)
    failed = False
    for source in args.artifacts:
        count = hits = 0
        for name, raw in members(source):
            count += 1
            reasons = inspect(name.encode('utf-8'), patterns) | inspect(raw, patterns)
            if reasons:
                hits += 1
                # Report the affected member, never the matched binary contents.
                print(f'{source.name}: {name} ({", ".join(sorted(reasons))})')
        print(f'{source.name}: {count} files, {hits} flagged')
        failed |= hits > 0 or count == 0
    return int(failed)


if __name__ == '__main__':
    sys.exit(main())
