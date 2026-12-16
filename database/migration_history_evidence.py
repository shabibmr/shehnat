#!/usr/bin/env python3
"""Offline comparison of independently collected migration receipts. Never creates DB history."""
import argparse
import json
import pathlib
import re
import sys
from migration_plan import inventory, plan

def reconcile(local, records):
    if not isinstance(records,list):
        raise ValueError("receipts must be a list")
    applied=[]
    references=set()
    for row in records:
        if not isinstance(row,dict) or set(row)!={"filename","sha256","evidence_ref"}:
            raise ValueError("receipt requires filename, sha256 and evidence_ref")
        ref=row["evidence_ref"]
        if not isinstance(ref,str) or not ref.strip() or len(ref)>500 or ref in references:
            raise ValueError("missing or duplicate evidence reference")
        references.add(ref)
        applied.append({"filename":row["filename"],"sha256":row["sha256"]})
    result=plan(local,applied)
    return {"status":"documentary_match_only","verifiedAgainstRepository":result["verified"],"pending":result["pending"],"databaseStateVerified":False,"bootstrapAuthorized":False,"evidenceReferences":len(references)}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--migrations",type=pathlib.Path,default=pathlib.Path(__file__).parent/"migrations")
    p.add_argument("--receipts",required=True,type=pathlib.Path)
    a=p.parse_args()
    try: print(json.dumps(reconcile(inventory(a.migrations),json.loads(a.receipts.read_text())),indent=2))
    except (OSError,ValueError) as e:
        print("History reconciliation refused: "+str(e),file=sys.stderr);return 1
    return 0

if __name__=="__main__":
    sys.exit(main())
