"""Read-only GitHub REST observations. No writes, token output, or automatic acceptance."""
import argparse
import json
import os
import re
from datetime import datetime, timezone
from urllib.parse import urlencode, urlparse
from urllib.request import Request, urlopen
from reconcile import sha

REPO = re.compile(r'[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+')


class GitHub:
    def __init__(self, repo, token=None):
        if not REPO.fullmatch(repo):
            raise ValueError('invalid repository')
        self.root = 'https://api.github.com/repos/' + repo
        self.token = token

    def get(self, path, **params):
        if not path.startswith('/') or path.startswith('//'):
            raise ValueError('invalid API path')
        headers = {'Accept':'application/vnd.github+json', 'X-GitHub-Api-Version':'2022-11-28'}
        if self.token:
            headers['Authorization'] = 'Bearer ' + self.token
        url = self.root + path + ('?' + urlencode(params) if params else '')
        with urlopen(Request(url, headers=headers), timeout=30) as response:
            return json.load(response)

    def pages(self, path, **params):
        result = []
        for page in range(1, 10001):
            rows = self.get(path, per_page=100, page=page, **params)
            if not isinstance(rows, list):
                raise ValueError('expected paginated list')
            result.extend(rows)
            if len(rows) < 100:
                return result
        raise ValueError('pagination limit exceeded')


def heads(api):
    out = {}
    for row in api.pages('/branches'):
        name = row['name']
        if name in out:
            raise ValueError('duplicate branch during pagination')
        out[name] = sha(row['commit']['sha'])
    return out


def open_prs(api):
    out = {}
    for row in api.pages('/pulls', state='open'):
        n = row['number']
        if n in out:
            raise ValueError('duplicate PR during pagination')
        out[n] = identity(row)
    return out


def identity(pr):
    return (sha(pr['head']['sha']), sha(pr['base']['sha']), pr['state'])


def writer(api, number):
    path = '/pulls/' + str(number)
    before = api.get(path)
    files = api.pages(path + '/files')
    after = api.get(path)
    stable = identity(before) == identity(after) and after['state'] == 'open'
    paths = set()
    for row in files:
        paths.add(row['filename'])
        if row.get('previous_filename'):
            paths.add(row['previous_filename'])
    complete = len(files) == after['changed_files'] and len(files) < 3000
    unique = len({x['filename'] for x in files}) == len(files)
    return {'pr':number,'head':after['head']['sha'],'base':after['base']['sha'],
            'paths':sorted(paths),'observed_files':len(files),'expected_files':after['changed_files'],
            'verified':stable and complete and unique}


def capture(api):
    branches_before, prs_before = heads(api), open_prs(api)
    rows = [writer(api,n) for n in sorted(prs_before)]
    branches_after, prs_after = heads(api), open_prs(api)
    complete = branches_before == branches_after and prs_before == prs_after and all(
        row['verified'] and (row['head'],row['base'],'open') == prs_after.get(row['pr']) for row in rows)
    return {'observed_at':datetime.now(timezone.utc).isoformat(),
            'branch_heads':branches_after,'active_writers':rows,
            'branch_scan_stable':branches_before==branches_after,
            'pr_scan_stable':prs_before==prs_after,'complete_observation':complete,
            'semantic_acceptance':'not_established'}


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('repository')
    args=p.parse_args()
    result=capture(GitHub(args.repository,os.environ.get('GH_TOKEN')))
    print(json.dumps(result,indent=2,sort_keys=True))
    return 0 if result['complete_observation'] else 1


if __name__=='__main__':
    raise SystemExit(main())
