import pathlib
import tempfile
import unittest
from migration_script import render
from migration_plan import inventory

class HistoryGuardTests(unittest.TestCase):
    def test_bootstrap_and_existing_history_guard(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=pathlib.Path(tmp)
            for name in ["000_base.sql","052_listing_evidence_access.sql","052_treasury_management.sql"]:
                (root/name).write_text("BEGIN;\nSELECT 1;\nCOMMIT;\n")
            for applied in [[],[{"filename":n,"sha256":v} for n,v in inventory(root).items()]]:
                sql=render(root,applied,"shehnat_test_history")
                self.assertIn("BEFORE UPDATE OR DELETE OR TRUNCATE",sql)
                self.assertIn("untrusted or legacy migration history requires explicit reconciliation",sql)
                self.assertIn("t.tgtype=58",sql)
                self.assertLess(sql.index("pg_advisory_lock"),sql.index("CREATE TRIGGER immutable_history"))
                self.assertLess(sql.index("untrusted or legacy migration history"),sql.index("applied history changed"))
