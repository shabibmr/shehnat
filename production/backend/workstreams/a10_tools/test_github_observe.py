import unittest
from github_observe import writer, capture, GitHub

A,B,C='a'*40,'b'*40,'c'*40


def pr(head=A,base=B,state='open',count=1):
    return {'number':1,'head':{'sha':head},'base':{'sha':base},'state':state,'changed_files':count}


class Fake:
    def __init__(self, after=None, files=None):
        self.after=after or pr()
        self.files=files if files is not None else [{'filename':'new','previous_filename':'old'}]
        self.reads=0
    def get(self,path):
        self.reads+=1
        return pr() if self.reads==1 else self.after
    def pages(self,path,**params):
        if path=='/branches': return [{'name':'main','commit':{'sha':B}}]
        if path=='/pulls': return [pr()]
        return self.files


class ObserveTests(unittest.TestCase):
    def test_rename_and_stable_head(self):
        row=writer(Fake(),1)
        self.assertTrue(row['verified'])
        self.assertEqual(row['paths'],['new','old'])
    def test_moved_base_head_closed_or_incomplete(self):
        for fake in (Fake(pr(head=C)),Fake(pr(base=C)),Fake(pr(state='closed')),Fake(pr(count=2)),Fake(files=[])):
            self.assertFalse(writer(fake,1)['verified'])
    def test_duplicate_files(self):
        self.assertFalse(writer(Fake(pr(count=2),[{'filename':'a'},{'filename':'a'}]),1)['verified'])
    def test_capture(self):
        self.assertTrue(capture(Fake())['complete_observation'])
        self.assertFalse(capture(Fake(pr(head=C)))['complete_observation'])
    def test_pagination(self):
        class API(GitHub):
            def get(self,path,**params):
                return [params['page']]*100 if params['page']==1 else [2]
        self.assertEqual(len(API('a/b').pages('/branches')),101)
