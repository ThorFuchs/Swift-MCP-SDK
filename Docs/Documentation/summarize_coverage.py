#!/usr/bin/env python3
"""Summarize a coverage.py matrix; classifications remain as recorded."""
import collections
import json
from pathlib import Path
import sys
if len(sys.argv) != 2:
    raise SystemExit('Usage: python3 summarize_coverage.py coverage.json')
x = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
modules = {}
for symbol in x['symbols']:
    data = modules.setdefault(symbol['module'], {'total': 0, 'comment_present': 0,
        'effective_comment_present': 0, 'semantic_reviewed': 0, 'source_reviewed': 0, 'graph_origin_reviewed': 0, 'kinds': {}})
    data['total'] += 1
    data['comment_present'] += int(symbol['comment_present'])
    data['effective_comment_present'] += int(symbol['effective_comment_present'])
    data['semantic_reviewed'] += int(symbol['semantic_review'] != 'unreviewed')
    data['source_reviewed'] += int(symbol['semantic_review'].startswith('source_reviewed'))
    data['graph_origin_reviewed'] += int(symbol['semantic_review'].startswith('graph_origin_reviewed'))
    kind = symbol['kind']
    data['kinds'][kind] = data['kinds'].get(kind, 0) + 1
summary = {'status': x['status'], 'source_commit': x['source_commit'], 'source_tree': x['source_tree'],
           'public_symbol_count': len(x['symbols']),
           'direct_comment_count': sum(s['comment_present'] for s in x['symbols']),
           'effective_comment_count': sum(s['effective_comment_present'] for s in x['symbols']),
           'semantic_reviewed_count': sum(s['semantic_review'] != 'unreviewed' for s in x['symbols']),
           'source_reviewed_count': sum(s['semantic_review'].startswith('source_reviewed') for s in x['symbols']),
           'graph_origin_reviewed_count': sum(s['semantic_review'].startswith('graph_origin_reviewed') for s in x['symbols']),
           'classifications': dict(collections.Counter(s['classification'] for s in x['symbols'])),
           'modules': dict(sorted(modules.items()))}
print(json.dumps(summary, indent=2))
