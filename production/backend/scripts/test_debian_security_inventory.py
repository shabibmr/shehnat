import unittest
from debian_security_inventory import assess, sources

class DebianEvidenceTests(unittest.TestCase):
    def test_source_identity_and_version(self):
        inventory = {"os": {"format": "shehnat-dpkg-installed-inventory", "componentCount": 1,
                             "components": [{"name": "libfixture:amd64", "version": "1:2.0-1+b1",
                                             "architecture": "amd64"}]}}
        line = "libfixture:amd64\t1:2.0-1+b1\tamd64\tinstalled\tfixture\t1:2.0-1"
        grouped = sources(line, inventory)
        self.assertEqual(grouped, {("fixture", "1:2.0-1"): ["libfixture:amd64"]})
        with self.assertRaises(ValueError):
            sources(line.replace("amd64", "arm64"), inventory)
        with self.assertRaises(ValueError):
            sources(line + "\n" + line, inventory)

    def test_open_old_fixed_and_unknown_are_not_cleared(self):
        def release(status, fixed=None):
            return {"releases": {"bookworm": {"status": status, "fixed_version": fixed}}}
        tracker = {"fixture": {"CVE-2026-1": release("resolved", "1:2.0-2"),
                               "CVE-2026-2": release("resolved", "1:2.0-1"),
                               "CVE-2026-3": release("open"),
                               "CVE-2026-4": release("undetermined"),
                               "CVE-2026-5": release("resolved", "0"),
                               "CVE-2026-6": release("resolved"),
                               "CVE-2026-7": {"releases": {"trixie": {"status": "open"}}}}}
        result = assess({("fixture", "1:2.0-1"): ["libfixture"], ("unknown", "1.0"): ["unknown"]},
                        tracker, "bookworm")
        self.assertEqual(result["resolvedOrNotAffected"], 2)
        self.assertEqual([f["verdict"] for f in result["findings"]],
                         ["installed_before_fix", "open", "undetermined", "fixed_version_unknown"])
        self.assertEqual(result["coverage"][0]["missingSuiteEntries"], 1)
        self.assertEqual(result["coverage"][1]["state"], "no_tracker_entry")
        self.assertFalse(result["releaseCertified"])
        with self.assertRaises(ValueError):
            assess({("fixture", "1.0"): ["fixture"]}, tracker, "unknown")

    def test_urgency_not_assigned_is_never_treated_as_low(self):
        tracker = {"fixture": {
            "CVE-test-1": {"releases": {"bookworm": {"status": "open", "urgency": "high"}}},
            "CVE-test-2": {"releases": {"bookworm": {"status": "open", "urgency": "not yet assigned"}}},
            "CVE-test-3": {"releases": {"bookworm": {"status": "undetermined"}}}}}
        result = assess({("fixture", "1.0"): ["fixture"], ("other", "1.0"): ["other"]},
                        tracker, "bookworm")
        self.assertEqual(result["findingCountsByUrgency"], {"high": 1, "unassigned_or_unknown": 2})
        self.assertEqual(result["findingCountsByVerdict"], {"open": 2, "undetermined": 1})
        self.assertEqual(result["sourcePackagesWithoutTrackerEntry"], 1)
        self.assertFalse(result["releaseCertified"])
