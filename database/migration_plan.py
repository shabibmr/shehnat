#!/usr/bin/env python3
"""Read-only migration inventory planner. Does not connect to or modify a database."""
import argparse
import hashlib
import json
import pathlib
import re
import sys

NAME = re.compile(r"^[0-9]{3}_[a-z0-9_]+\.sql$")
LEGACY = {"052_listing_evidence_access.sql", "052_treasury_management.sql"}

def inventory(directory):
    result = {}
    groups = {}
    for path in sorted(pathlib.Path(directory).glob("*.sql")):
        if not NAME.fullmatch(path.name) or path.is_symlink() or not path.is_file():
            raise ValueError("invalid migration file: " + path.name)
        groups.setdefault(path.name[:3], set()).add(path.name)
        result[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    if not result:
        raise ValueError("empty inventory")
    for prefix, names in groups.items():
        if len(names) > 1 and names != LEGACY:
            raise ValueError("duplicate migration prefix: " + prefix)
    if groups.get("052") != LEGACY:
        raise ValueError("historical 052 pair missing")
    return result

def plan(local, applied):
    if not isinstance(applied, list):
        raise ValueError("applied inventory must be a list of full filename/checksum records")
    verified = {}
    for row in applied:
        if not isinstance(row, dict) or set(row) != {"filename", "sha256"}:
            raise ValueError("invalid applied record")
        name, digest = row["filename"], row["sha256"]
        if not isinstance(name, str) or name not in local or name in verified:
            raise ValueError("unknown or duplicate applied identity")
        if not isinstance(digest, str) or digest != local[name]:
            raise ValueError("checksum mismatch: " + name)
        verified[name] = digest
    # A gap before the last applied migration must be reconciled explicitly.
    # This catches partial 052 application and parallel branch out-of-order history.
    last = max(verified, default="")
    missing = sorted(name for name in local if name < last and name not in verified)
    if missing:
        raise ValueError("out-of-order applied inventory: " + ", ".join(missing))
    return {"mode": "plan_only", "verified": sorted(verified),
            "pending": [{"filename": name, "sha256": local[name]} for name in sorted(local) if name not in verified]}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--migrations", type=pathlib.Path, default=pathlib.Path(__file__).parent / "migrations")
    parser.add_argument("--applied", required=True, type=pathlib.Path, help="independently verified operator export; [] only for proven empty disposable DB")
    args = parser.parse_args()
    try:
        print(json.dumps(plan(inventory(args.migrations), json.loads(args.applied.read_text(encoding="utf-8"))), indent=2))
    except (OSError, ValueError) as exc:
        print("Migration plan refused: " + str(exc), file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
