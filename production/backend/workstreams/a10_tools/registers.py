"""Read captured canonical IBD tables and complete PR path observations."""
import re
from reconcile import sha

ID = re.compile(r'IBD-(?:\d{2}|M\d+)')
OWNER = re.compile(r'A\d{2}')


def canonical_rows(markdown):
    rows = {}
    for line in markdown.splitlines():
        if not line.startswith('| P'):
            continue
        cells = [x.strip() for x in line.strip('|').split('|')]
        if len(cells) < 2 or not ID.fullmatch(cells[1]):
            continue
        if len(cells) != 6 or not OWNER.fullmatch(cells[4]) or cells[1] in rows:
            raise ValueError('malformed or duplicate canonical IBD row')
        priority, key, mapping, requirement, owner, support = cells
        rows[key] = dict(id=key, priority=priority, mapping=mapping, requirement=requirement, owner=owner, support=support)
    if not rows:
        raise ValueError('canonical register not found')
    return rows


def validate_register(markdown, dataset):
    canonical = canonical_rows(markdown)
    actual = {}
    for row in dataset['requirements']:
        if row['id'] in actual:
            raise ValueError('duplicate dataset row')
        actual[row['id']] = row
    if len(set(dataset['required_ids'])) != len(dataset['required_ids']) or set(dataset['required_ids']) != set(canonical):
        raise ValueError('required IDs differ from canonical register')
    return {'missing': sorted(canonical.keys()-actual.keys()), 'extra': sorted(actual.keys()-canonical.keys()),
            'changed': sorted(k for k in canonical.keys() & actual.keys() if any(canonical[k][f] != actual[k][f] for f in ('owner','requirement')))}


def writer_snapshot(expected_prs, observations):
    expected = set(expected_prs)
    if len(expected) != len(expected_prs):
        raise ValueError('duplicate expected PR')
    actual = {}
    for row in observations:
        n = row['pr']
        if type(n) is not int or n <= 0 or n in actual:
            raise ValueError('invalid or duplicate PR')
        paths = row['paths']
        if not isinstance(paths, list) or any(not isinstance(p, str) or not p for p in paths) or len(set(paths)) != len(paths):
            raise ValueError('invalid path inventory')
        actual[n] = {'pr': n, 'paths': sorted(paths)}
        if row.get('head') is not None:
            actual[n]['head'] = sha(row['head'])
    return {'missing': sorted(expected-actual.keys()), 'extra': sorted(actual.keys()-expected),
            'unverified_heads': sorted(n for n,v in actual.items() if 'head' not in v),
            'active_writers': [actual[n] for n in sorted(actual)]}
