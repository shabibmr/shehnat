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

if __name__=="__main__": unittest.main()
