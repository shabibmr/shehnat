#!/usr/bin/env python3
"""Summarize Flutter JSON test events without copying test names or error text."""
import json
import sys
from pathlib import Path

def summarize(lines):
    tests = {}
    done = None
    for line in lines:
        try:
            e = json.loads(line)
        except ValueError:
            continue
        if not isinstance(e, dict):
            continue
        if e.get("type") == "testStart":
            tests[e["test"]["id"]] = None
        elif e.get("type") == "testDone" and not e.get("hidden", False):
            tests[e["testID"]] = "skipped" if e.get("skipped") else e.get("result")
        elif e.get("type") == "testDone" and e.get("hidden", False):
            tests.pop(e["testID"], None)
        elif e.get("type") == "done":
            done = e
    counts = {k: list(tests.values()).count(k) for k in ("success", "failure", "error", "skipped")}
    incomplete = len(tests) - sum(counts.values())
    return {"tests":len(tests), **counts, "incomplete":incomplete,
            "runner_success":bool(done and done.get("success")),
            "accepted":bool(done and done.get("success") and counts["success"] and not any([counts["failure"], counts["error"], counts["skipped"], incomplete]))}

if __name__ == "__main__":
    data = summarize(Path(sys.argv[1]).read_text().splitlines())
    Path(sys.argv[2]).write_text(json.dumps(data, indent=2)+"\n")
    print(json.dumps(data))
    sys.exit(0 if data["accepted"] else 1)
