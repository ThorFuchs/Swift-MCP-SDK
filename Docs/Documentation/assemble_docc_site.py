#!/usr/bin/env python3
"""Assemble a DocC static archive with a small project-site entry page."""
import argparse
import pathlib
import re
import shutil

ENTRY = '''<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta http-equiv="refresh" content="0; url=./documentation/">
  <title>Swift MCP SDK</title>
  <link rel="icon" href="./favicon.svg" type="image/svg+xml">
</head>
<body>
  <main>
    <h1>Swift MCP SDK</h1>
    <p><a href="./documentation/">Open the Swift MCP SDK documentation</a></p>
  </main>
</body>
</html>
'''


def validate_archive(archive):
    """Reject unsafe inputs; this is a preliminary screen, not publication approval."""
    blocked_names = {'.git', '.env', '.netrc', 'credentials.json', 'Package.resolved',
                     'SPRINT4-evidence', 'SPRINT5-evidence'}
    blocked_suffixes = {'.swift', '.log', '.pem', '.key', '.p12', '.pfx', '.sqlite', '.db'}
    literal_markers = (b'file:///', b'/Users/', b'/private/tmp/',
                       b'-----BEGIN PRIVATE KEY-----', b'-----BEGIN OPENSSH PRIVATE KEY-----')
    credential_markers = (re.compile(rb'ghp_[A-Za-z0-9]{36,}'),
                          re.compile(rb'github_pat_[A-Za-z0-9_]{40,}'),
                          re.compile(rb'AKIA[0-9A-Z]{16}'))
    for path in archive.rglob('*'):
        if path.is_symlink():
            raise ValueError(f'archive contains a symbolic link: {path.relative_to(archive)}')
        if (path.name in blocked_names or any(part in ('Sources', 'Tests') for part in path.relative_to(archive).parts)
                or (path.is_file() and path.suffix.lower() in blocked_suffixes)):
            raise ValueError(f'archive contains a private-source or evidence candidate: {path.relative_to(archive)}')
        if path.is_file():
            data = path.read_bytes()
            if any(marker in data for marker in literal_markers) or any(r.search(data) for r in credential_markers):
                raise ValueError(f'archive contains a local-path or credential marker: {path.relative_to(archive)}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=pathlib.Path, required=True)
    parser.add_argument('--output', type=pathlib.Path, required=True)
    args = parser.parse_args()
    archive = args.archive.resolve(strict=True)
    output = args.output.resolve()
    if not archive.is_dir() or not (archive / 'index.html').is_file():
        parser.error('archive must be an existing static DocC archive')
    if not (archive / 'documentation' / 'index.html').is_file():
        parser.error('archive does not contain the canonical documentation entry')
    if output.exists() or output == archive or archive in output.parents:
        parser.error('output must be a new path outside the source archive')
    validate_archive(archive)
    shutil.copytree(archive, output, symlinks=False)
    # Preserve the source archive's root shell alongside the publication entry.
    (output / 'docc-original-root.html').write_bytes((archive / 'index.html').read_bytes())
    (output / 'index.html').write_text(ENTRY, encoding='utf-8')
    print(f'Assembled {output} from {archive}; source archive was not modified.')


if __name__ == '__main__':
    main()
