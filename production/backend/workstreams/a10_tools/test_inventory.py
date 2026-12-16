import copy
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from inventory import ingest, freshness, commit_tree, local_heads, summarize

A, B = 'a'*40, 'b'*40


def fixture():
    return {'refs':[{'branch':'main','head':A,'inventory':0},{'branch':'old','head':B,'inventory':1}],
            'inventorySets':[[['001_one.sql',A]],[['001_one.sql',B]]],
            'coverage':{'branchCount':2,'uniqueSets':2,'mainHead':A,'mainFiles':1,'maxNumericId':1,'observedAt':'fixture','unresolved':[]}}


class InventoryTests(unittest.TestCase):
    def test_expand_and_variants(self):
        refs, variants = ingest(fixture())
        self.assertEqual(refs['old']['paths']['001_one.sql'], B)
        self.assertEqual(len(variants['1']),2)

    def test_reject_invalid(self):
        for mutate in (lambda d: d['refs'].append(d['refs'][0]),
                       lambda d: d['refs'][1].update(branch='main'),
                       lambda d: d['refs'][1].update(inventory=-1),
                       lambda d: d['refs'][1].update(inventory=True),
                       lambda d: d['refs'][1].update(head='bad'),
                       lambda d: d['inventorySets'][0].append(['001_one.sql',B]),
                       lambda d: d['coverage'].update(mainFiles=2),
                       lambda d: d['coverage'].update(maxNumericId=2)):
            d=fixture()
            mutate(d)
            with self.assertRaises(ValueError): ingest(d)

    def test_freshness(self):
        refs,_=ingest(fixture())
        self.assertEqual(freshness(refs,{'main':B,'new':A}),{'changed':['main'],'new':['new'],'missing':['old'],'unchanged':[]})

    def test_deterministic(self):
        d=fixture()
        a=summarize(json.dumps(d).encode())
        d['refs'].reverse()
        b=summarize(json.dumps(d).encode())
        a.pop('source_blob'); b.pop('source_blob')
        self.assertEqual(a,b)

    def test_real_git_objects(self):
        with tempfile.TemporaryDirectory() as tmp:
            def run(*args):
                return subprocess.check_output(['git','-C',tmp,*args],stderr=subprocess.DEVNULL).decode().strip()
            run('init','-b','main')
            run('config','user.name','Fixture')
            run('config','user.email','fixture@example.invalid')
            Path(tmp,'file.txt').write_text('fixture')
            run('add','file.txt'); run('commit','-m','fixture')
            head=run('rev-parse','HEAD')
            self.assertEqual(local_heads(tmp,'refs/heads/'),{'main':head})
            self.assertEqual(commit_tree(tmp,head)['file.txt']['blob'],run('rev-parse','HEAD:file.txt'))
            with self.assertRaises(ValueError): commit_tree(tmp,run('rev-parse','HEAD:file.txt'))


if __name__ == '__main__': unittest.main()
