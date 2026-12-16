"""A09 harness unit tests plus explicit real two-cluster integration entrypoint."""
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import a09_cross_cluster_restore as restore


class RestoreGuards(unittest.TestCase):
    def test_archive_integrity_and_symlink(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            path = root / "fixture.dump"
            path.write_bytes(b"synthetic archive")
            expected = restore.digest(path)
            restore.verify_archive(path, expected)
            with self.assertRaisesRegex(RuntimeError, "invalid expected digest"):
                restore.verify_archive(path, "bad")
            path.write_bytes(b"tampered archive")
            with self.assertRaisesRegex(RuntimeError, "archive checksum mismatch"):
                restore.verify_archive(path, expected)
            link = root / "link.dump"
            link.symlink_to(path)
            with self.assertRaisesRegex(RuntimeError, "invalid archive"):
                restore.digest(link)

    def test_environment_excludes_inherited_database_settings(self):
        with patch.dict(os.environ, {"PGHOST": "external.invalid",
                                    "PGHOSTADDR": "192.0.2.1",
                                    "PGDATABASE": "live", "PGPASSWORD": "unrelated",
                                    "PGSERVICE": "live"}):
            env = restore.environment(Path("/tmp/private"), Path("/bin"))
            self.assertEqual(set(k for k in env if k.startswith("PG")),
                             {"PGPASSFILE", "PGSERVICEFILE"})
            self.assertEqual(restore.environment(Path("/tmp/private"),
                                                 Path("/bin"), "synthetic")
                             ["PGPASSWORD"], "synthetic")

    def test_expected_rejection_must_be_specific(self):
        def fail():
            raise RuntimeError("wrong error")
        with self.assertRaisesRegex(RuntimeError, "unexpected rejection"):
            restore.expect_rejection(fail, "checksum mismatch")
        with self.assertRaisesRegex(RuntimeError, "expected rejection did not occur"):
            restore.expect_rejection(lambda: None, "checksum mismatch")

    def test_restore_checks_digest_and_empty_target_before_restore(self):
        class Fake:
            calls = []
            def sql(self, statement):
                self.calls.append("empty-check")
                return "occupied"
            def command(self, *args):
                self.calls.append("restore")
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "fixture.dump"
            path.write_bytes(b"synthetic")
            c = Fake()
            with self.assertRaisesRegex(RuntimeError, "archive checksum mismatch"):
                restore.restore(c, path, "0" * 64)
            self.assertEqual(c.calls, [])
            with self.assertRaisesRegex(RuntimeError, "restore target must be empty"):
                restore.restore(c, path, restore.digest(path))
            self.assertEqual(c.calls, ["empty-check"])

    def test_connection_cannot_target_external_database_or_arbitrary_role(self):
        with tempfile.TemporaryDirectory() as d:
            c = restore.Cluster(Path(d) / "cluster", Path("/bin"))
            self.assertIn("--host=" + str(c.socket), c.connection())
            with self.assertRaisesRegex(RuntimeError, "unexpected database"):
                c.connection(db="live")
            with self.assertRaisesRegex(RuntimeError, "unexpected role"):
                c.connection(user="other")

    def test_binary_major_mismatch_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)
            for tool in restore.TOOLS:
                (path / tool).touch()
            def version(_bin, _home, tool, _args):
                return tool + " (PostgreSQL) " + ("18.1" if tool == "psql" else "17.2")
            with patch.object(restore, "invoke", side_effect=version):
                with self.assertRaisesRegex(RuntimeError, "mixed PostgreSQL"):
                    restore.binary_major(path, path)


if __name__ == "__main__":
    unittest.main()
