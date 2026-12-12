#!/usr/bin/env python3
"""Local disposable PostgreSQL backup/restore helper. Never target a deployed database."""
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import sys

def target(name, port, user):
    if not re.fullmatch(r"shehnat_(?:ci|test|disposable)_[a-z0-9_]{1,40}", name):
        raise ValueError("disposable database name required")
    if not 1024 <= port <= 65535 or not re.fullmatch(r"[a-zA-Z_][a-zA-Z0-9_]{0,62}", user):
        raise ValueError("invalid local target")
    return ["--host=127.0.0.1", f"--port={port}", f"--username={user}", f"--dbname={name}", "--no-password"]

def environment():
    return {k:v for k,v in os.environ.items() if not k.startswith("PG") or k in {"PGPASSFILE","PGPASSWORD"}}

def run(args, capture=False):
    return subprocess.run(args, env=environment(), check=True, text=capture, stdout=subprocess.PIPE if capture else None).stdout

def digest(path):
    with path.open("rb") as f:
        h=hashlib.sha256()
        for block in iter(lambda:f.read(1024*1024),b""):
            h.update(block)
        return h.hexdigest()

def ensure_empty(connection):
    sql = """SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM pg_namespace WHERE nspname NOT IN ('public','pg_catalog','information_schema','pg_toast') AND nspname NOT LIKE 'pg_temp_%' AND nspname NOT LIKE 'pg_toast_temp_%') AND NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public') AND NOT EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public') THEN 'empty' ELSE 'occupied' END"""
    result=run(["psql","-X","-At","-v","ON_ERROR_STOP=1",*connection,"-c",sql],True)
    if result.strip()!="empty": raise ValueError("restore target must be empty")

def backup(connection,path):
    checksum=path.with_suffix(path.suffix+".sha256")
    if checksum.exists(): raise ValueError("checksum destination exists")
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    try:
        with os.fdopen(fd,"wb") as output:
            subprocess.run(["pg_dump","--format=custom",*connection],env=environment(),check=True,stdout=output)
        value=digest(path)
        with checksum.open("x",encoding="ascii") as f:
            f.write(value+"\n")
    except BaseException:
        path.unlink(missing_ok=True)
        raise
    return value

def restore(connection,path):
    if path.is_symlink() or not path.is_file(): raise ValueError("invalid archive")
    expected=path.with_suffix(path.suffix+".sha256").read_text(encoding="ascii").strip()
    if not re.fullmatch(r"[0-9a-f]{64}",expected) or digest(path)!=expected:
        raise ValueError("backup checksum mismatch")
    ensure_empty(connection)
    run(["pg_restore","--single-transaction","--exit-on-error","--no-owner",*connection,str(path)])

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("action",choices=["backup","restore","history"])
    p.add_argument("--database",required=True)
    p.add_argument("--port",required=True,type=int)
    p.add_argument("--user",required=True)
    p.add_argument("--archive",type=pathlib.Path)
    a=p.parse_args()
    try:
        c=target(a.database,a.port,a.user)
        if a.action=="history":
            print(run(["psql","-X","-At","-v","ON_ERROR_STOP=1",*c,"-c","SELECT coalesce(jsonb_agg(jsonb_build_object('filename',filename,'sha256',sha256) ORDER BY filename),'[]'::jsonb) FROM shehnat_migration.history"],True).strip())
        elif not a.archive: raise ValueError("archive required")
        elif a.action=="backup": print(backup(c,a.archive))
        else: restore(c,a.archive)
    except (ValueError,OSError,subprocess.CalledProcessError) as e:
        print("Disposable backup operation failed: "+type(e).__name__,file=sys.stderr)
        return 1
    return 0

if __name__=="__main__":
    sys.exit(main())
