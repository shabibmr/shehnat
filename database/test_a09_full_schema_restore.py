import unittest
from unittest.mock import patch
from pathlib import Path
import tempfile
import a09_full_schema_restore as m

class RecoveryTests(unittest.TestCase):
    def test_duplicate_migration(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); (root/"migrations").mkdir()
            for name in ("001_a.sql","001_b.sql"): (root/"migrations"/name).write_text("SELECT 1;")
            with patch.object(m,"ROOT",root), self.assertRaisesRegex(RuntimeError,"duplicate migration"):
                m.inventory()
    def test_inventory_hash_changes(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); (root/"migrations").mkdir()
            f=root/"migrations"/"001_a.sql";f.write_text("SELECT 1;")
            with patch.object(m,"ROOT",root):
                old=m.inventory();f.write_text("SELECT 2;")
                self.assertNotEqual(old,m.inventory())
    def test_root_refused(self):
        with patch.object(m.os,"geteuid",return_value=0),patch.object(m,"cluster") as cluster:
            with self.assertRaisesRegex(RuntimeError,"unprivileged"): m.run("/invalid")
            cluster.assert_not_called()
    def test_open_gate_rejected(self):
        class Cluster:
            def sql(self,statement): return "1"
        with self.assertRaisesRegex(RuntimeError,"financial gate open"): m.gates_closed(Cluster())
    def test_missing_required_gate_rejected(self):
        class Cluster:
            def sql(self, statement):
                return "8" if "DISTINCT key" in statement else "0"
        with self.assertRaisesRegex(RuntimeError,"required financial gate missing"):
            m.gates_closed(Cluster())

    def test_empty_gate_inventory_rejected(self):
        class Cluster:
            def sql(self, statement):
                return "0"
        with self.assertRaisesRegex(RuntimeError,"required financial gate missing"):
            m.gates_closed(Cluster())

    def test_all_required_gates_checked_and_closed(self):
        statements=[]
        class Cluster:
            def sql(self, statement):
                statements.append(statement)
                return "9" if "DISTINCT key" in statement else "0"
        m.gates_closed(Cluster())
        self.assertEqual(len(m.REQUIRED_FINANCIAL_GATES),9)
        self.assertEqual(len(set(m.REQUIRED_FINANCIAL_GATES)),9)
        self.assertIn("value IS DISTINCT FROM 'false'::jsonb",statements[0])
        self.assertIn("key LIKE 'finance.%enabled'",statements[0])
        self.assertIn("key LIKE 'trade.%enabled'",statements[0])
        self.assertIn("value='false'::jsonb",statements[1])
        for gate in m.REQUIRED_FINANCIAL_GATES:
            self.assertIn("'" + gate + "'",statements[1])

    def test_seed_inventory_rejects_empty_and_symlink(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); (root/"seeds").mkdir()
            with patch.object(m,"ROOT",root):
                with self.assertRaisesRegex(RuntimeError,"no seeds"):
                    m.seed_inventory()
                original=root/"outside.sql"; original.write_text("SELECT 1;")
                (root/"seeds"/"001_a.sql").symlink_to(original)
                with self.assertRaisesRegex(RuntimeError,"invalid seed"):
                    m.seed_inventory()

    def test_seed_inventory_binds_content_and_membership(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); (root/"seeds").mkdir()
            f=root/"seeds"/"001_a.sql"; f.write_text("SELECT 1;")
            with patch.object(m,"ROOT",root):
                old=m.seed_inventory()
                f.write_text("SELECT 2;")
                self.assertNotEqual(old,m.seed_inventory())
                old=m.seed_inventory()
                (root/"seeds"/"002_b.sql").write_text("SELECT 3;")
                self.assertNotEqual(old,m.seed_inventory())

    def test_checked_sql_rejects_changed_input_before_execution(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"seed.sql"; f.write_text("SELECT 1;")
            expected=m.digest(f); f.write_text("SELECT 2;")
            with patch.object(m,"psql") as unused:
                with self.assertRaisesRegex(RuntimeError,"SQL input changed"):
                    m.apply_checked_sql(None,f,expected)
                unused.assert_not_called()

    def test_checked_sql_rejects_mutation_during_execution(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"seed.sql"; f.write_text("SELECT 1;")
            class Cluster:
                def connection(self): return []
                def command(self,tool,args): f.write_text("SELECT 2;")
            with self.assertRaisesRegex(RuntimeError,"SQL input changed during execution"):
                m.apply_checked_sql(Cluster(),f,m.digest(f))

    def test_snapshot_requires_nonempty_business_fingerprint(self):
        with patch.object(m,"gates_closed"),patch.object(m,"restricted_probe"),patch.object(m,"rows_fingerprint"),patch.object(m,"reference_fingerprint"),patch.object(m,"business_fingerprint",side_effect=ValueError("synthetic business data invalid")):
            with self.assertRaisesRegex(ValueError,"synthetic business data invalid"):
                m.snapshot(object())

    def test_login_rejects_missing_synthetic_wallet(self):
        class Cluster:
            def sql(self,statement,**kwargs):
                return "a09_login:a09_login" if "current_user" in statement else "0"
        with self.assertRaisesRegex(RuntimeError,"restricted synthetic wallet read missing"):
            m.login_probe(Cluster(),"synthetic")

if __name__=="__main__": unittest.main()
