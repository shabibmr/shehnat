import unittest
from reconcile import compare, report

A, B = 'a'*40, 'b'*40


def fixture():
    return {'required_ids': ['IBD-01', 'IBD-02'], 'current_heads': {'old': A, 'main': B},
            'active_writers': [{'pr': 2, 'paths': ['x']}, {'pr': 1, 'paths': ['x', 'y']}],
            'requirements': [{'id': 'IBD-01', 'owner': 'A05', 'requirement': 'receipt',
                              'comparisons': [{'path': 'x', 'historical': 'old', 'current': 'main', 'historical_head': A, 'current_head': B, 'historical_blob': A, 'current_blob': A}]}]}


class ReconciliationTests(unittest.TestCase):
    def test_blob_relations(self):
        self.assertEqual(compare(A, A), 'identical_blob')
        self.assertEqual(compare(A, B), 'divergent_blob')
        self.assertEqual(compare(A, 'missing'), 'missing_current_path')
        self.assertEqual(compare('missing', B), 'current_only_path')
        self.assertEqual(compare(None, B), 'unverified')
        self.assertEqual(compare('missing', 'missing'), 'both_missing')
        with self.assertRaises(ValueError): compare('bad', B)

    def test_missing_coverage_and_conflicts(self):
        out = report(fixture())
        self.assertEqual(out['coverage']['missing'], ['IBD-02'])
        self.assertEqual(out['write_set_conflicts'], {'x': [1, 2]})
        self.assertEqual(out['requirements'][0]['semantic_acceptance'], 'not_established')

    def test_stale_evidence(self):
        data = fixture()
        data['current_heads']['main'] = A
        self.assertTrue(report(data)['requirements'][0]['comparisons'][0]['stale_or_unverified_head'])
        del data['current_heads']['main']
        self.assertTrue(report(data)['requirements'][0]['comparisons'][0]['stale_or_unverified_head'])

    def test_duplicates_and_unknown(self):
        data = fixture()
        data['requirements'].append(data['requirements'][0])
        with self.assertRaises(ValueError): report(data)
        data = fixture()
        data['requirements'][0]['id'] = 'unknown'
        with self.assertRaises(ValueError): report(data)

    def test_deterministic_order(self):
        data = fixture()
        before = report(data)
        data['active_writers'].reverse()
        self.assertEqual(report(data), before)


if __name__ == '__main__': unittest.main()
