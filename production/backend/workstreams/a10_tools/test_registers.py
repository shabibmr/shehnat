import unittest
from registers import canonical_rows, validate_register, writer_snapshot

TABLE = '| P0.1 | IBD-01 | INV-10 | receipt | A05 | A04 |'


class RegisterTests(unittest.TestCase):
    def test_canonical(self):
        self.assertEqual(canonical_rows(TABLE)['IBD-01']['mapping'],'INV-10')
        data={'required_ids':['IBD-01'],'requirements':[{'id':'IBD-01','owner':'A05','requirement':'receipt'}]}
        self.assertEqual(validate_register(TABLE,data),{'missing':[],'extra':[],'changed':[]})
        data['requirements'][0]['owner']='A01'
        self.assertEqual(validate_register(TABLE,data)['changed'],['IBD-01'])

    def test_duplicate_or_missing_register(self):
        for raw in ('', TABLE+'\n'+TABLE):
            with self.assertRaises(ValueError): canonical_rows(raw)

    def test_writer_coverage(self):
        out=writer_snapshot([1,2],[{'pr':1,'paths':['z','a']}])
        self.assertEqual(out['missing'],[2])
        self.assertEqual(out['unverified_heads'],[1])
        self.assertEqual(out['active_writers'][0]['paths'],['a','z'])
        with self.assertRaises(ValueError): writer_snapshot([1],[{'pr':1,'paths':['a','a']}])
