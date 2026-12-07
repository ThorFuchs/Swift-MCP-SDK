#!/usr/bin/env python3
"""Assemble a DocC static archive with a small project-site entry page."""
import argparse
import pathlib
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
    shutil.copytree(archive, output, symlinks=True)
    # Preserve the source archive's root shell alongside the publication entry.
    (output / 'docc-original-root.html').write_bytes((archive / 'index.html').read_bytes())
    (output / 'index.html').write_text(ENTRY, encoding='utf-8')
    print(f'Assembled {output} from {archive}; source archive was not modified.')


if __name__ == '__main__':
    main()
