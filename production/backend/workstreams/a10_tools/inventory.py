"""Validate B01's captured inventory and compare with a read-only local Git clone."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from reconcile import sha

NUMBER = re.compile(r'^(\d+)_.*\.sql$')


def ingest(data):
    sets, refs, coverage = data['inventorySets'], data['refs'], data['coverage']
    if len(refs) != coverage['branchCount'] or len(sets) != coverage['uniqueSets']:
        raise ValueError('inventory coverage mismatch')
    expanded, variants, normalized = {}, {}, []
    for entries in sets:
        paths = {}
        for name, blob in entries:
            if not isinstance(name, str) or not NUMBER.fullmatch(name) or '/' in name or name in paths:
                raise ValueError('invalid or duplicate migration filename')
            paths[name] = sha(blob)
            variants.setdefault(int(NUMBER.fullmatch(name)[1]), set()).add((name, blob))
        normalized.append(paths)
    for ref in refs:
        name, idx = ref['branch'], ref['inventory']
        if not isinstance(name, str) or not name or name in expanded:
            raise ValueError('duplicate or invalid branch')
        if type(idx) is not int or not 0 <= idx < len(sets):
            raise ValueError('invalid inventory index')
        expanded[name] = {'head': sha(ref['head']), 'paths': normalized[idx]}
    if 'main' not in expanded or expanded['main']['head'] != coverage['mainHead'] or len(expanded['main']['paths']) != coverage['mainFiles']:
        raise ValueError('main coverage mismatch')
    if max(variants, default=-1) != coverage['maxNumericId']:
        raise ValueError('numeric coverage mismatch')
    return expanded, {str(n): sorted(v) for n, v in sorted(variants.items()) if len(v) > 1}


def freshness(snapshot, heads):
    for value in heads.values():
        sha(value)
    return {'changed': sorted(n for n in snapshot.keys() & heads.keys() if snapshot[n]['head'] != heads[n]),
            'new': sorted(heads.keys() - snapshot.keys()),
            'missing': sorted(snapshot.keys() - heads.keys()),
            'unchanged': sorted(n for n in snapshot.keys() & heads.keys() if snapshot[n]['head'] == heads[n])}


def git(repo, *args):
    return subprocess.run(['git', '-C', str(repo), *args], check=True, stdout=subprocess.PIPE).stdout


def commit_tree(repo, commit):
    sha(commit)
    if git(repo, 'cat-file', '-t', commit).strip() != b'commit':
        raise ValueError('expected commit object')
    result = {}
    for entry in git(repo, 'ls-tree', '-rz', commit).split(b'\0'):
        if not entry:
            continue
        meta, path = entry.split(b'\t', 1)
        mode, kind, blob = meta.decode('ascii').split()
        if kind == 'blob':
            result[path.decode('utf-8', errors='surrogateescape')] = {'mode': mode, 'blob': sha(blob)}
    return result


def local_heads(repo, prefix):
    if prefix not in ('refs/heads/', 'refs/remotes/origin/'):
        raise ValueError('unsupported ref namespace')
    result = {}
    for row in git(repo, 'for-each-ref', '--format=%(refname)%09%(objectname)', prefix).decode().splitlines():
        ref, head = row.split('\t')
        if ref == 'refs/remotes/origin/HEAD':
            continue
        result[ref[len(prefix):]] = sha(head)
    return result


def summarize(raw, heads=None):
    data = json.loads(raw)
    expanded, variants = ingest(data)
    return {'source_blob': hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),
            'observed_at': data['coverage']['observedAt'],
            'branch_count': len(expanded), 'unique_sets': len(data['inventorySets']),
            'main_files': len(expanded['main']['paths']), 'max_numeric_id': data['coverage']['maxNumericId'],
            'numeric_blob_variants': variants, 'freshness': None if heads is None else freshness(expanded, heads),
            'unresolved_from_source': data['coverage']['unresolved'],
            'semantic_acceptance': 'not_established'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inventory', type=Path)
    parser.add_argument('--repo', type=Path)
    parser.add_argument('--ref-prefix', default='refs/remotes/origin/')
    args = parser.parse_args()
    heads = local_heads(args.repo, args.ref_prefix) if args.repo else None
    print(json.dumps(summarize(args.inventory.read_bytes(), heads), sort_keys=True, indent=2))


if __name__ == '__main__':
    main()
