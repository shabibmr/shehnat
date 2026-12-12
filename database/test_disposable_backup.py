import pathlib
import tempfile
import unittest
from unittest.mock import patch
from disposable_backup import target, restore, digest

class BackupTests(unittest.TestCase):
    def test_local_target_only(self):
        self.assertIn("--host=127.0.0.1",target("shehnat_test_upgrade",5432,"test_owner"))
        for name in ["shehnat_production","postgres","host=remote"]:
            with self.assertRaises(ValueError): target(name,5432,"test_owner")
    def test_checksum_fail_before_restore(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=pathlib.Path(tmp)/"backup.dump"
            path.write_bytes(b"archive")
            path.with_suffix(".dump.sha256").write_text("0"*64)
            with patch("disposable_backup.run") as run:
                with self.assertRaises(ValueError): restore([],path)
                run.assert_not_called()
            path.with_suffix(".dump.sha256").write_text(digest(path))
            with patch("disposable_backup.run",return_value="occupied\n") as run:
                with self.assertRaises(ValueError): restore([],path)
                self.assertEqual(run.call_count,1)
