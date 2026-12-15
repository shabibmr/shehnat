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
if __name__=="__main__": unittest.main()
