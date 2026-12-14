"""Offline A10 evidence inventory. Blob identity is not semantic acceptance."""
import argparse
import json
import re
from pathlib import Path

SHA = re.compile(r'[0-9a-f]{40}')


def sha(value):
    if not isinstance(value, str) or not SHA.fullmatch(value):
        raise ValueError('expected exact Git SHA-1')
    return value


def observation(value):
    if value is None:
        return ('unverified', None)
    if value == 'missing':
        return ('missing', None)
    return ('present', sha(value))


def compare(old, new):
    a, b = observation(old), observation(new)
    if 'unverified' in (a[0], b[0]):
        return 'unverified'
    if a[0] == b[0] == 'missing':
        return 'both_missing'
    if b[0] == 'missing':
        return 'missing_current_path'
    if a[0] == 'missing':
        return 'current_only_path'
    return 'identical_blob' if a[1] == b[1] else 'divergent_blob'


def report(data):
    expected = set(data['required_ids'])
    if len(expected) != len(data['required_ids']):
        raise ValueError('duplicate canonical ID')
    current = {k: sha(v) for k, v in data['current_heads'].items()}
    writers = {}
    for pr in data['active_writers']:
        for path in pr['paths']:
            writers.setdefault(path, set()).add(pr['pr'])
    rows, seen = [], set()
    for item in data['requirements']:
        key = item['id']
        if key in seen or key not in expected:
            raise ValueError('duplicate or unknown requirement: ' + key)
        seen.add(key)
        checks = []
        for ev in item.get('comparisons', []):
            stale = any(current.get(ev[k]) != sha(ev[k + '_head']) for k in ('historical', 'current'))
            status = compare(ev.get('historical_blob'), ev.get('current_blob'))
            checks.append({'path': ev['path'], 'historical': ev['historical'], 'current': ev['current'],
                           'historical_head': ev['historical_head'], 'current_head': ev['current_head'],
                           'historical_blob': ev.get('historical_blob'), 'current_blob': ev.get('current_blob'),
                           'blob_relation': status, 'stale_or_unverified_head': stale,
                           'active_writers': sorted(writers.get(ev['path'], set()))})
        rows.append({'id': key, 'owner': item['owner'], 'requirement': item['requirement'],
                     'review': item.get('review', 'unverified'),
                     'semantic_acceptance': 'not_established',
                     'comparisons': sorted(checks, key=lambda x: (x['path'], x['historical'], x['current'], x['historical_head'], x['current_head'], str(x['historical_blob']), str(x['current_blob'])))})
    return {'coverage': {'expected': len(expected), 'recorded': len(seen), 'missing': sorted(expected - seen)},
            'write_set_conflicts': {k: sorted(v) for k, v in sorted(writers.items()) if len(v) > 1},
            'requirements': sorted(rows, key=lambda x: x['id'])}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inventory', type=Path)
    args = parser.parse_args()
    result = report(json.loads(args.inventory.read_text(encoding='utf-8')))
    print(json.dumps(result, indent=2, sort_keys=True))
    return 1 if result['coverage']['missing'] else 0


if __name__ == '__main__':
    raise SystemExit(main())
