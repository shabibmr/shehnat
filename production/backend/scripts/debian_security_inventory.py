"""Evidence-only Debian source-package vulnerability assessment.

Compare installed source versions against an exact downloaded Debian Security
Tracker snapshot, using dpkg's Debian version ordering. Never treat absent
coverage, open/undetermined issues or missing fixed versions as certified safe.
"""
import argparse
from collections import Counter
import functools
import hashlib
import json
import pathlib
import re
import subprocess

PACKAGE = re.compile(r"[a-z0-9][a-z0-9+.-]*")
BINARY = re.compile(r"[a-z0-9][a-z0-9+.-]*(?::[a-z0-9-]+)?")
VERSION = re.compile(r"[0-9][A-Za-z0-9.+:~_-]*")
ARCH = re.compile(r"[a-z0-9-]+")
TRACKER = "https://security-tracker.debian.org/tracker/data/json"

@functools.lru_cache(maxsize=32768)
def at_least(installed, fixed):
    if not VERSION.fullmatch(installed) or not VERSION.fullmatch(fixed):
        raise ValueError("invalid Debian version")
    result = subprocess.run(["dpkg", "--compare-versions", installed, "ge", fixed],
                            capture_output=True, timeout=5, check=False)
    if result.returncode not in (0, 1):
        raise ValueError("Debian version comparison failed")
    return result.returncode == 0

def sources(tsv, inventory):
    if inventory["os"]["format"] != "shehnat-dpkg-installed-inventory":
        raise ValueError("invalid OS inventory format")
    expected = {(p["name"], p["version"], p["architecture"])
                for p in inventory["os"]["components"]}
    if not expected or len(expected) != inventory["os"]["componentCount"]:
        raise ValueError("invalid OS inventory count")
    observed, grouped = set(), {}
    for line in tsv.splitlines():
        fields = line.split("\t")
        if len(fields) != 6:
            raise ValueError("invalid source package record")
        binary, version, arch, status, source, source_version = fields
        if status != "installed":
            continue
        if not all((BINARY.fullmatch(binary), VERSION.fullmatch(version),
                    ARCH.fullmatch(arch), PACKAGE.fullmatch(source),
                    VERSION.fullmatch(source_version))):
            raise ValueError("invalid installed source identity")
        key = (binary, version, arch)
        if key in observed:
            raise ValueError("duplicate installed source identity")
        observed.add(key)
        grouped.setdefault((source, source_version), []).append(binary)
    if observed != expected:
        raise ValueError("source mapping disagrees with installed binary inventory")
    return grouped

def assess(grouped, tracker, suite):
    if suite != "bookworm" or not isinstance(tracker, dict) or not tracker:
        raise ValueError("unsupported or unavailable Debian tracker")
    findings, coverage, resolved = [], [], 0
    for (name, version), binaries in sorted(grouped.items()):
        advisories = tracker.get(name)
        if advisories is None:
            coverage.append({"source": name, "version": version, "state": "no_tracker_entry"})
            continue
        if not isinstance(advisories, dict):
            raise ValueError("unexpected tracker package schema")
        assessed, missing = 0, 0
        for advisory, entry in sorted(advisories.items()):
            if not isinstance(entry, dict) or not isinstance(entry.get("releases"), dict):
                raise ValueError("unexpected tracker advisory schema")
            release = entry["releases"].get(suite)
            if release is None:
                missing += 1
                continue
            if not isinstance(release, dict):
                raise ValueError("unexpected tracker release schema")
            status = release.get("status")
            fixed = release.get("fixed_version")
            assessed += 1
            if status == "resolved" and isinstance(fixed, str) and VERSION.fullmatch(fixed):
                if fixed == "0" or at_least(version, fixed):
                    resolved += 1
                    continue
                verdict = "installed_before_fix"
            elif status == "open":
                verdict = "open"
            elif status == "undetermined":
                verdict = "undetermined"
            elif status == "resolved":
                verdict = "fixed_version_unknown"
            else:
                raise ValueError("unexpected tracker status")
            urgency = release.get("urgency")
            if urgency not in ("unimportant", "low", "medium", "high", "critical"):
                urgency = "unassigned_or_unknown"
            findings.append({"source": name, "version": version, "binaries": sorted(binaries),
                             "advisory": advisory, "status": status, "fixedVersion": fixed,
                             "verdict": verdict, "urgency": urgency})
        coverage.append({"source": name, "version": version, "state": "tracker_entry",
                         "assessed": assessed, "missingSuiteEntries": missing})
    return {"sourcePackageCount": len(grouped), "resolvedOrNotAffected": resolved,
            "findings": findings, "coverage": coverage,
            "findingCountsByUrgency": dict(sorted(Counter(f["urgency"] for f in findings).items())),
            "findingCountsByVerdict": dict(sorted(Counter(f["verdict"] for f in findings).items())),
            "sourcePackagesWithoutTrackerEntry": sum(c["state"] == "no_tracker_entry" for c in coverage),
            "releaseCertified": False}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory", type=pathlib.Path, required=True)
    parser.add_argument("--sources", type=pathlib.Path, required=True)
    parser.add_argument("--os-release", type=pathlib.Path, required=True)
    parser.add_argument("--tracker", type=pathlib.Path, required=True)
    parser.add_argument("--image-id", type=pathlib.Path, required=True)
    args = parser.parse_args()
    release = args.os_release.read_text().splitlines()
    if not any(x in release for x in ("ID=debian", 'ID="debian"')) or not any(
            x in release for x in ("VERSION_CODENAME=bookworm", 'VERSION_CODENAME="bookworm"')):
        raise ValueError("actual image is not Debian bookworm")
    image_id = args.image_id.read_text().strip()
    if not re.fullmatch(r"sha256:[a-f0-9]{64}", image_id):
        raise ValueError("invalid image identity")
    raw = args.tracker.read_bytes()
    if not raw or len(raw) > 100_000_000:
        raise ValueError("tracker snapshot size invalid")
    inventory_bytes = args.inventory.read_bytes()
    source_bytes = args.sources.read_bytes()
    result = assess(sources(source_bytes.decode("utf8"), json.loads(inventory_bytes)),
                    json.loads(raw), "bookworm")
    result.update({"imageId": image_id, "suite": "bookworm", "tracker": TRACKER,
                   "trackerSha256": hashlib.sha256(raw).hexdigest(),
                   "inventorySha256": hashlib.sha256(inventory_bytes).hexdigest(),
                   "sourceMappingSha256": hashlib.sha256(source_bytes).hexdigest(),
                   "scope": "Debian tracker evidence only, not full vulnerability certification"})
    print(json.dumps(result, sort_keys=True, indent=2))

if __name__ == "__main__":
    main()
