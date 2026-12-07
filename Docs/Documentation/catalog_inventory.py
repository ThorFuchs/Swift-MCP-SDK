#!/usr/bin/env python3
"""List catalog pages and their literal DocC links, without claiming link validity."""
import json
from pathlib import Path
import re
import subprocess
root = Path(__file__).resolve().parents[2]
pages = []
for catalog in sorted((root / 'Sources').glob('*/*.docc')):
    module = catalog.parent.name
    catalog_pages = sorted(catalog.rglob('*.md'))
    all_text = '\n'.join(path.read_text(encoding='utf-8') for path in catalog_pages)
    for path in catalog_pages:
        text = path.read_text(encoding='utf-8')
        doc_links = re.findall(r'<doc:([^>]+)>', text)
        references = re.findall(r'``([^`]+)``', text)
        named = re.search(r'^#\s+(.+)$', text, re.M)
        is_root = path.name == module + '.md'
        pages.append({'module': module, 'page': str(path.relative_to(root)),
                      'title_markup': named.group(1) if named else None,
                      'module_landing_page': is_root,
                      'referenced_by_explicit_local_doc_link': is_root or bool(re.search(r'<doc:' + re.escape(path.stem) + r'>', all_text)),
                      'doc_links': doc_links, 'symbol_links': references,
                      'review_status': 'partial', 'link_resolution': 'not_run'})
print(json.dumps({'source_commit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip(),
                  'method': 'literal source markup; does not parse Swift or verify DocC links', 'pages': pages}, indent=2))
