import pathlib
import tempfile
import unittest
from migration_plan import inventory, plan

class PlannerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        for name in ("000_base.sql","052_listing_evidence_access.sql","052_treasury_management.sql","069_staff.sql"):
            (self.root / name).write_text("BEGIN; COMMIT;\n")
        self.local = inventory(self.root)
    def applied(self, names):
        return [{"filename": n, "sha256": self.local[n]} for n in names]
    def test_plan_and_noop(self):
        names = sorted(self.local)
        self.assertEqual(len(plan(self.local, [])["pending"]), 4)
        self.assertEqual(plan(self.local, self.applied(names))["pending"], [])
        self.assertEqual(plan(self.local, self.applied(names[:3]))["pending"][0]["filename"], names[3])
    def test_gap_checksum_duplicate_unknown(self):
        names = sorted(self.local)
        for rows in (self.applied(names[1:]), self.applied(names[:1])*2,
                     [{"filename": names[0], "sha256": "wrong"}],
                     [{"filename": "052", "sha256": self.local[names[0]]}]):
            with self.assertRaises(ValueError):
                plan(self.local, rows)
    def test_new_collision_and_missing_legacy(self):
        (self.root / "069_other.sql").write_text("SELECT 1;")
        with self.assertRaises(ValueError):
            inventory(self.root)
        (self.root / "069_other.sql").unlink()
        (self.root / "052_treasury_management.sql").unlink()
        with self.assertRaises(ValueError):
            inventory(self.root)

if __name__ == "__main__":
    unittest.main()
