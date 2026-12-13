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

    def test_alternate_bootstrap_receipt_cannot_close_history_gap(self):
        local={"000_uuidv7_compat.sql":"a"*64,"001_foundation.sql":"b"*64,"039_deferred_ledger_trigger_context.sql":"c"*64}
        records=[{"filename":"001_foundation.sql","sha256":"b"*64,"evidence_ref":"receipt:001"},{"filename":"039_deferred_ledger_trigger_context.sql","sha256":"c"*64,"evidence_ref":"receipt:039"}]
        with self.assertRaisesRegex(ValueError,"out-of-order applied inventory: 000_uuidv7_compat.sql"):
            reconcile(local,records)
        with self.assertRaisesRegex(ValueError,"checksum mismatch: 000_uuidv7_compat.sql"):
            reconcile(local,[{"filename":"000_uuidv7_compat.sql","sha256":"d"*64,"evidence_ref":"alternate bootstrap"}]+records)
