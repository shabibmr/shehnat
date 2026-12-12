import unittest
from migration_history_evidence import reconcile

class HistoryEvidenceTests(unittest.TestCase):
    def test_match_does_not_authorize_bootstrap(self):
        name="000_base.sql"
        result=reconcile({name:"a"*64},[{"filename":name,"sha256":"a"*64,"evidence_ref":"operator-log:1"}])
        self.assertFalse(result["databaseStateVerified"])
        self.assertFalse(result["bootstrapAuthorized"])
        self.assertEqual(result["verifiedAgainstRepository"],[name])
    def test_reject_missing_and_mismatch(self):
        local={"000_base.sql":"a"*64}
        for records in [[{"filename":"000_base.sql","sha256":"a"*64}], [{"filename":"000_base.sql","sha256":"b"*64,"evidence_ref":"log:1"}]]:
            with self.assertRaises(ValueError): reconcile(local,records)
