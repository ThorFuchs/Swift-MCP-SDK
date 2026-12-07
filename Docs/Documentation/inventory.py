#!/usr/bin/env python3
"""Report literal product/target declarations and target-local catalogs in this checkout.

This static inventory is not a replacement for a resolved SwiftPM graph.
"""
import json
import pathlib
import re
import subprocess
root = pathlib.Path(__file__).resolve().parents[2]
manifest = (root / 'Package.swift').read_text(encoding='utf-8')
products = re.findall(r'\.library\(name:\s*"([^"]+)"', manifest)
targets = re.findall(r'\.target\(name:\s*"([^"]+)"', manifest)
catalogs = sorted(p.parent.name for p in (root / 'Sources').glob('*/*.docc'))
print(json.dumps({
    'source_commit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip(),
    'method': 'static literal manifest and target-local filesystem inventory; no resolution',
    'products': products, 'source_targets': targets, 'catalog_modules': catalogs,
    'products_without_catalogs': sorted(set(products) - set(catalogs)),
    'nonproduct_targets': sorted(set(targets) - set(products)),
    'symbol_graph_status': 'NOT_ASSESSED_BY_STATIC_INVENTORY',
}, indent=2))
