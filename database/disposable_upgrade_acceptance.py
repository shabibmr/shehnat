#!/usr/bin/env python3
"""Explicit local disposable-only acceptance harness. Never run on deployed or shared clusters."""
import argparse
import json
import pathlib
import shutil
import subprocess
import tempfile
import sys
from migration_plan import inventory, plan
from migration_script import render
from disposable_backup import target, ensure_empty, backup, restore, run, environment
from disposable_restore_evidence import reference_fingerprint, acl_fingerprint
from disposable_security_restore import business_fingerprint, security_fingerprint, restricted_probe

def psql(connection, statement, allow_failure=False):
    result=subprocess.run(["psql","-X","-q","-At","-v","ON_ERROR_STOP=1",*connection],
                          input=statement,text=True,env=environment(),capture_output=True)
    if not allow_failure:
        if result.returncode:
            # This harness is restricted to synthetic disposable databases. Emit the
            # primary server diagnostic, not the input SQL, connection or row details.
            for line in result.stderr.splitlines():
                if line.startswith(("ERROR:", "FATAL:", "psql: error:")):
                    print("Disposable SQL failure: " + line[:300], file=sys.stderr)
                    break
        result.check_returncode()
    return result

def history(connection):
    result=psql(connection,"SELECT coalesce(jsonb_agg(jsonb_build_object('filename',filename,'sha256',sha256) ORDER BY filename),'[]'::jsonb) FROM shehnat_migration.history;")
    return json.loads(result.stdout)

def schema_fingerprint(connection):
    # Compare table/column shape, not global roles, owner identity or security acceptance.
    query="""SELECT encode(sha256(convert_to(coalesce(jsonb_agg(to_jsonb(q) ORDER BY table_schema,table_name,ordinal_position),'[]'::jsonb)::text,'UTF8')),'hex')
 FROM (SELECT table_schema,table_name,ordinal_position,column_name,data_type,is_nullable,column_default FROM information_schema.columns WHERE table_schema IN ('public','shehnat_migration')) q;"""
    return psql(connection,query).stdout.strip()

def assert_complete(directory, connection):
    applied=history(connection)
    if plan(inventory(directory),applied)["pending"]:
        raise ValueError("migration history incomplete")
    return applied

def acceptance(directory, source_name, restore_name, port, user, cutoff):
    if source_name==restore_name:
        raise ValueError("source and restore database must differ")
    source=target(source_name,port,user)
    destination=target(restore_name,port,user)
    local=inventory(directory)
    if not 52<=cutoff<int(max(local)[:3]):
        raise ValueError("cutoff must retain historical 052 pair and leave pending migrations")
    ensure_empty(source)
    ensure_empty(destination)
    versions=[psql(c,"SHOW server_version_num;").stdout.strip() for c in (source,destination)]
    if versions[0]!=versions[1] or not versions[0].isdigit() or int(versions[0])//10000 not in (17,18):
        raise ValueError("expected matching PostgreSQL 17/18 disposable databases")
    with tempfile.TemporaryDirectory(prefix="shehnat-upgrade-") as tmp:
        tmp=pathlib.Path(tmp)
        initial=tmp/"initial";initial.mkdir()
        full=tmp/"full";full.mkdir()
        for name in local:
            shutil.copyfile(directory/name,full/name)
            if int(name[:3])<=cutoff:
                shutil.copyfile(directory/name,initial/name)
        psql(source,render(initial,[],source_name))
        first=assert_complete(initial,source)
        psql(source,render(full,first,source_name))
        final=assert_complete(full,source)
        # Re-running against exact history must be a no-op.
        psql(source,render(full,final,source_name))
        if history(source)!=final: raise ValueError("no-op changed history")
        before=schema_fingerprint(source)
        # Intentional failure in a NEW synthetic migration, never modify repository SQL.
        marker="999_acceptance_rollback_probe.sql"
        if marker in local or any(n.startswith("999_") for n in local):
            raise ValueError("rollback probe identity collision")
        probe=full/marker
        probe.write_text("BEGIN;\nCREATE TABLE public.shehnat_acceptance_rollback_probe(id integer);\nSELECT 1/0;\nCOMMIT;\n",encoding="utf-8")
        failure=psql(source,render(full,final,source_name),allow_failure=True)
        probe.unlink()
        if failure.returncode==0 or history(source)!=final or schema_fingerprint(source)!=before:
            raise ValueError("failed migration did not roll back atomically")
        # Seed checked-in reference data only after migration upgrade.
        seeds=directory.parent/"seeds"
        seed_files=sorted(seeds.glob("*.sql"))
        if not seed_files: raise ValueError("reference seeds unavailable")
        for seed in seed_files:
            psql(source,seed.read_text(encoding="utf-8"))
        psql(source,(directory.parent/"disposable_business_fixture.sql").read_text(encoding="utf-8"))
        business_hash=business_fingerprint(source,psql)
        security_hash=security_fingerprint(source,psql)
        restricted_probe(source,psql)
        data_hash=reference_fingerprint(source,psql)
        acl_hash=acl_fingerprint(source,psql)
        archive=tmp/"acceptance.dump"
        backup(source,archive)
        restore(destination,archive)
        if assert_complete(full,destination)!=final or schema_fingerprint(destination)!=before:
            raise ValueError("restored migration history or schema shape differs")
        if reference_fingerprint(destination,psql)!=data_hash or acl_fingerprint(destination,psql)!=acl_hash:
            raise ValueError("restored reference data or explicit grants differ")
        if business_fingerprint(destination,psql)!=business_hash or security_fingerprint(destination,psql)!=security_hash:
            raise ValueError("restored business data or security metadata differs")
        restricted_probe(destination,psql)
    return {"status":"passed_disposable_schema_acceptance","postgresVersion":versions[0],"initialMigrations":len(first),"finalMigrations":len(final),"rollbackVerified":True,"historyAndColumnShapeRestored":True,"referenceDataRestored":True,"explicitNonOwnerGrantsRestored":True,"syntheticWalletJournalRestored":True,"securityMetadataMatched":True,"restrictedProbesPassed":True,"securityAndDataAcceptance":False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source",required=True);p.add_argument("--restore",required=True)
    p.add_argument("--port",required=True,type=int);p.add_argument("--user",required=True)
    p.add_argument("--cutoff",type=int,default=52)
    p.add_argument("--confirm-isolated-disposable-cluster",action="store_true",required=True)
    a=p.parse_args()
    try:
        result=acceptance(pathlib.Path(__file__).parent/"migrations",a.source,a.restore,a.port,a.user,a.cutoff)
        print(json.dumps(result,indent=2))
    except (ValueError,OSError,subprocess.CalledProcessError) as e:
        print("Disposable acceptance failed: "+type(e).__name__,file=sys.stderr);return 1
    return 0

if __name__=="__main__":
    sys.exit(main())
