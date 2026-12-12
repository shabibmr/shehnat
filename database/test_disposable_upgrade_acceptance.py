import unittest
from unittest.mock import patch
from pathlib import Path
from disposable_upgrade_acceptance import acceptance, assert_complete

class AcceptanceGuardTests(unittest.TestCase):
    def test_identical_target_refused(self):
        with patch("disposable_upgrade_acceptance.ensure_empty") as check:
            with self.assertRaises(ValueError):
                acceptance(Path("."),"shehnat_test_same","shehnat_test_same",5432,"test_owner",52)
            check.assert_not_called()
    def test_non_disposable_refused(self):
        with patch("disposable_upgrade_acceptance.ensure_empty") as check:
            with self.assertRaises(ValueError):
                acceptance(Path("."),"shehnat_production","shehnat_test_restore",5432,"test_owner",52)
            check.assert_not_called()
    def test_incomplete_history_refused(self):
        with patch("disposable_upgrade_acceptance.history",return_value=[]), patch("disposable_upgrade_acceptance.inventory",return_value={"052_listing_evidence_access.sql":"a","052_treasury_management.sql":"b"}):
            with self.assertRaises(ValueError):
                assert_complete(Path("."),[])

    def test_restricted_probe_sql_is_dollar_quoted_and_rolled_back(self):
        from disposable_security_restore import restricted_probe
        with patch('disposable_upgrade_acceptance.psql') as execute:
            restricted_probe([], execute)
            sql = execute.call_args.args[1]
            self.assertEqual(sql.count('DO $$'), 2)
            self.assertEqual(sql.count('END $$;'), 2)
            self.assertIn('SET LOCAL ROLE shehnat_api_trade', sql)
            self.assertTrue(sql.endswith('ROLLBACK;'))
