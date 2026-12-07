#!/usr/bin/env python3
"""Static source inventory of the current literal SwiftPM manifest (no evaluation)."""
import argparse
import json
from pathlib import Path
import re
import subprocess


def balanced(text, start, opening, closing):
    depth = 0
    quoted = escaped = False
    for pos in range(start, len(text)):
        char = text[pos]
        if quoted:
            if escaped:
                escaped = False
            elif char == '\\':
                escaped = True
            elif char == '"':
                quoted = False
        elif char == '"':
            quoted = True
        elif char == opening:
            depth += 1
        elif char == closing:
            depth -= 1
            if depth == 0:
                return text[start + 1:pos]
    raise ValueError(f'unbalanced {opening}{closing}')


def dependency_items(body):
    match = re.search(r'\bdependencies\s*:\s*\[', body)
    if not match:
        return []
    contents = balanced(body, match.end() - 1, '[', ']')
    items, start, parens, brackets, quoted, escaped = [], 0, 0, 0, False, False
    for pos, char in enumerate(contents + ','):
        if quoted:
            if escaped: escaped = False
            elif char == '\\': escaped = True
            elif char == '"': quoted = False
        elif char == '"': quoted = True
        elif char == '(': parens += 1
        elif char == ')': parens -= 1
        elif char == '[': brackets += 1
        elif char == ']': brackets -= 1
        elif char == ',' and not parens and not brackets:
            item = contents[start:pos].strip()
            if item:
                internal = re.fullmatch(r'"([^"\n]+)"', item)
                external = re.match(r'\.product\(\s*name\s*:\s*"([^"]+)"\s*,\s*package\s*:\s*"([^"]+)"', item)
                if internal: items.append({'kind': 'target', 'name': internal.group(1)})
                elif external: items.append({'kind': 'external_product', 'name': external.group(1), 'package': external.group(2), 'condition': item if '.when(' in item else None})
                else: raise ValueError(f'unrecognized dependency expression: {item}')
            start = pos + 1
    return items


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[2])
    root = parser.parse_args().root.resolve()
    manifest = (root / 'Package.swift').read_text(encoding='utf-8')
    products = {}
    for match in re.finditer(r'\.library\(\s*name\s*:\s*"([^"]+)"\s*,\s*targets\s*:\s*\[([^\]]+)\]', manifest):
        names = re.findall(r'"([^"]+)"', match.group(2))
        if not names or match.group(1) in products: raise ValueError('invalid product')
        products[match.group(1)] = names
    targets = {}
    for match in re.finditer(r'\.target\(\s*name\s*:\s*"([^"]+)"', manifest):
        name = match.group(1)
        if name in targets: raise ValueError('duplicate target: ' + name)
        body = balanced(manifest, match.start() + len('.target'), '(', ')')
        catalog = root / 'Sources' / name / (name + '.docc')
        targets[name] = {'dependencies': dependency_items(body),
                         'catalog': str(catalog.relative_to(root)) if catalog.is_dir() else None}
    if not products or not targets: raise ValueError('manifest inventory is empty')
    for names in products.values():
        if not set(names) <= set(targets): raise ValueError('unknown product target')
    example_root = root / 'Examples'
    examples = [{'directory': p.name, 'standalone_package': (p / 'Package.swift').is_file()}
                for p in sorted(example_root.iterdir()) if p.is_dir()]
    out = {'source_commit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip(),
           'method': 'static literal SwiftPM manifest parser; not package resolution',
           'products': products, 'source_targets': targets, 'example_directories': examples,
           'nonproduct_targets': sorted(set(targets) - {n for x in products.values() for n in x}),
           'missing_product_catalogs': sorted(p for p, ts in products.items() if not all(targets[t]['catalog'] for t in ts))}
    print(json.dumps(out, indent=2))


if __name__ == '__main__':
    main()
