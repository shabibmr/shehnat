import pathlib
import tempfile
import unittest
from migration_plan import inventory
from migration_script import render

class ScriptTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=pathlib.Path(self.tmp.name)
        for n in ["000_base.sql","052_listing_evidence_access.sql","052_treasury_management.sql"]:
            (self.root/n).write_text("BEGIN;\nSELECT 1;\nCOMMIT;\n")
    def test_atomic_history_and_guard(self):
        sql=render(self.root,[],"shehnat_test_upgrade")
        self.assertIn("pg_advisory_lock",sql)
        self.assertEqual(sql.count("INSERT INTO shehnat_migration.history"),3)
        self.assertIn("applied history changed",sql)
        self.assertIn("SELECT 1;\n\nINSERT INTO",sql)
    def test_existing_history_and_refusal(self):
        local=inventory(self.root)
        rows=[{"filename":n,"sha256":v} for n,v in local.items()]
        self.assertNotIn("INSERT INTO shehnat_migration.history",render(self.root,rows,"shehnat_ci_upgrade"))
        with self.assertRaises(ValueError):
            render(self.root,[],"shehnat_production")
        (self.root/"000_base.sql").write_text("SELECT 1;")
        with self.assertRaises(ValueError):
            render(self.root,[],"shehnat_test_upgrade")
