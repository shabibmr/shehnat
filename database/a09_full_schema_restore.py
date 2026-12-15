#!/usr/bin/env python3
"""Isolated full-schema recovery rehearsal; no external database connections."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import tempfile
from types import SimpleNamespace
from a09_cross_cluster_restore import cluster, binary_major, require, digest, restore
from disposable_restore_evidence import reference_fingerprint, acl_fingerprint
from disposable_security_restore import restricted_probe, business_fingerprint

ROOT = Path(__file__).resolve().parent

def inventory():
    files=sorted((ROOT/"migrations").glob("*.sql"))
    require(bool(files),"no migrations")
    groups={}
    for f in files:
        require(f.is_file() and not f.is_symlink(),"invalid migration file")
        require(re.fullmatch(r"[0-9]{3}_[a-z0-9_]+\.sql",f.name),"invalid migration identity")
        groups.setdefault(f.name[:3],[]).append(f.name)
    for prefix,names in groups.items():
        require(len(names)==1 or (prefix=="052" and names==["052_listing_evidence_access.sql","052_treasury_management.sql"]),"duplicate migration identity")
    return [(f.name,digest(f)) for f in files]

def seed_inventory():
    directory=ROOT/"seeds"
    require(directory.is_dir() and not directory.is_symlink(),"invalid seed directory")
    files=sorted(directory.glob("*.sql"))
    require(bool(files),"no seeds")
    for f in files:
        require(f.is_file() and not f.is_symlink(),"invalid seed")
    return [(f.name,digest(f)) for f in files]

def apply_checked_sql(c,path,expected):
    require(digest(path)==expected,"SQL input changed")
    c.command("psql",["-X","-q","-v","ON_ERROR_STOP=1",*c.connection(),"-f",path])
    require(digest(path)==expected,"SQL input changed during execution")

def psql(c,sql):
    return SimpleNamespace(stdout=c.sql(sql))

def rows_fingerprint(c):
    names=json.loads(c.sql("SELECT coalesce(jsonb_agg(relname ORDER BY relname),'[]') FROM pg_class WHERE relnamespace='public'::regnamespace AND relkind IN ('r','p')"))
    require(len(names)>=40,"incomplete schema")
    rows=[]
    for name in names:
        ident='"'+name.replace('"','""')+'"'
        data=c.sql("SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),'[]') FROM public."+ident+" t")
        rows.append((name,hashlib.sha256(data.encode()).hexdigest()))
    return hashlib.sha256(json.dumps(rows,separators=(",",":")).encode()).hexdigest()

def role_definitions(c,reverse=False):
    return c.sql("""SELECT coalesce(string_agg(format('CREATE ROLE %I %s %s %s %s %s %s %s;',rolname,
    CASE WHEN rolcanlogin THEN 'LOGIN' ELSE 'NOLOGIN' END,
    CASE WHEN rolsuper THEN 'SUPERUSER' ELSE 'NOSUPERUSER' END,
    CASE WHEN rolinherit THEN 'INHERIT' ELSE 'NOINHERIT' END,
    CASE WHEN rolcreaterole THEN 'CREATEROLE' ELSE 'NOCREATEROLE' END,
    CASE WHEN rolcreatedb THEN 'CREATEDB' ELSE 'NOCREATEDB' END,
    CASE WHEN rolreplication THEN 'REPLICATION' ELSE 'NOREPLICATION' END,
    CASE WHEN rolbypassrls THEN 'BYPASSRLS' ELSE 'NOBYPASSRLS' END), E'\\n' ORDER BY rolname """+("DESC" if reverse else "ASC")+"""),'')
    FROM pg_roles WHERE rolname NOT LIKE 'pg_%' AND rolname <> 'postgres'""")

def memberships(c):
    return c.sql("""SELECT coalesce(string_agg(format('GRANT %I TO %I WITH ADMIN %s, INHERIT %s, SET %s GRANTED BY %I;',r.rolname,m.rolname,a.admin_option,a.inherit_option,a.set_option,g.rolname), E'\\n' ORDER BY r.rolname,m.rolname,g.rolname),'')
    FROM pg_auth_members a JOIN pg_roles r ON r.oid=a.roleid JOIN pg_roles m ON m.oid=a.member JOIN pg_roles g ON g.oid=a.grantor
    WHERE r.rolname NOT LIKE 'pg_%' OR m.rolname NOT LIKE 'pg_%'""")

def security(c):
    return c.sql("""WITH items AS (
    SELECT 'schema' k,nspname name,jsonb_build_array(pg_get_userbyid(nspowner)) v FROM pg_namespace WHERE nspname IN ('public','shehnat_migration')
    UNION ALL SELECT 'relation',n.nspname||'.'||c.relname,jsonb_build_array(pg_get_userbyid(c.relowner),c.relrowsecurity,c.relforcerowsecurity) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','shehnat_migration')
    UNION ALL SELECT 'column',n.nspname||'.'||c.relname||'.'||a.attname,jsonb_build_array(CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable) FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace CROSS JOIN LATERAL aclexplode(a.attacl) x WHERE n.nspname IN ('public','shehnat_migration')
    UNION ALL SELECT 'routine',n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||')',jsonb_build_array(pg_get_userbyid(p.proowner),p.prosecdef,p.proconfig) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','shehnat_migration')
    UNION ALL SELECT 'policy',schemaname||'.'||tablename||'.'||policyname,to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','shehnat_migration')
    UNION ALL SELECT 'default',pg_get_userbyid(d.defaclrole)||':'||coalesce(n.nspname,'global')||':'||d.defaclobjtype,jsonb_build_array(CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable) FROM pg_default_acl d LEFT JOIN pg_namespace n ON n.oid=d.defaclnamespace CROSS JOIN LATERAL aclexplode(d.defaclacl) x
    ) SELECT encode(sha256(convert_to(coalesce(jsonb_agg(jsonb_build_array(k,name,v) ORDER BY k,name,v::text),'[]')::text,'UTF8')),'hex') FROM items""")

# Match the mandatory release-switch inventory in production/local/verify-runtime.sh.
REQUIRED_FINANCIAL_GATES = (
    "finance.cancellation_refunds_enabled",
    "finance.expense_payments_enabled",
    "finance.internal_funding_enabled",
    "finance.sale_proceeds_enabled",
    "finance.sale_receipts_enabled",
    "finance.shareholder_funding_enabled",
    "finance.treasury_funding_enabled",
    "finance.treasury_overrun_enabled",
    "finance.withdrawal_requests_enabled",
)

def gates_closed(c):
    # Check additional finance/trade gates too. Missing required rows must not
    # produce a vacuous pass, and SQL NULL or non-boolean JSON must fail.
    require(c.sql("""SELECT count(*) FROM public.system_settings WHERE
        (key LIKE 'finance.%enabled' OR key LIKE 'trade.%enabled')
        AND value IS DISTINCT FROM 'false'::jsonb""")=="0","financial gate open")
    required = ",".join("'" + key + "'" for key in REQUIRED_FINANCIAL_GATES)
    require(c.sql("SELECT count(DISTINCT key) FROM public.system_settings WHERE key IN (" +
        required + ") AND value='false'::jsonb")==str(len(REQUIRED_FINANCIAL_GATES)),
        "required financial gate missing or not closed")

def snapshot(c):
    gates_closed(c)
    restricted_probe(c,psql)
    return (rows_fingerprint(c),reference_fingerprint(c,psql),business_fingerprint(c,psql),acl_fingerprint(c,psql),security(c),role_definitions(c),memberships(c))

def login_probe(c,password):
    args={"user":"a09_login","password":password}
    require(c.sql("SELECT current_user||':'||session_user",**args)=="a09_login:a09_login","restricted login mismatch")
    count=c.sql("SELECT count(*) FROM public.ledger_balances WHERE balance_cents=9007199254740993",**args)
    require(re.fullmatch(r"[1-9][0-9]*",count) is not None,"restricted synthetic wallet read missing")
    c.sql("UPDATE public.ledger_entries SET amount_cents=amount_cents WHERE false",rejection="42501",**args)
    c.sql("SET ROLE postgres",rejection="42501",**args)
    c.sql("SELECT payload_encrypted FROM public.payment_webhook_events LIMIT 1",rejection="42501",**args)
    c.sql("SELECT 1",user="a09_login",password=secrets.token_hex(32),rejection="password authentication failed")

def run(bin_dir):
    require(os.name=="posix" and os.geteuid()!=0,"unprivileged local runner required")
    bin_dir=Path(bin_dir).resolve(strict=True)
    root=Path(tempfile.mkdtemp(prefix="a09-full-",dir="/tmp"))
    try:
        major=binary_major(bin_dir,root)
        original=inventory()
        seeds=seed_inventory()
        fixture=ROOT/"disposable_business_fixture.sql"
        fixture_digest=digest(fixture)
        password=secrets.token_hex(32)
        with cluster(root/"source",bin_dir) as src, cluster(root/"target",bin_dir) as dst:
            require(src.sql("SELECT system_identifier FROM pg_control_system()")!=dst.sql("SELECT system_identifier FROM pg_control_system()"),"clusters not distinct")
            for name,checksum in original:
                f=ROOT/"migrations"/name
                apply_checked_sql(src,f,checksum)
            for name,checksum in seeds:
                apply_checked_sql(src,ROOT/"seeds"/name,checksum)
            gates_closed(src)
            # Reuse the existing disposable-only synthetic ledger fixture.
            # No release switch is changed to manufacture a positive balance.
            apply_checked_sql(src,fixture,fixture_digest)
            src.sql("CREATE ROLE a09_login LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS INHERIT; GRANT shehnat_financial_read TO a09_login; ALTER ROLE a09_login PASSWORD '"+password+"'")
            login_probe(src,password)
            expected=snapshot(src)
            dst.sql(role_definitions(src,reverse=True))
            dst.sql(memberships(src))
            dst.sql("ALTER ROLE a09_login PASSWORD '"+password+"'")
            archive=root/"full.dump"
            src.command("pg_dump",["--format=custom","--file="+str(archive),*src.connection()])
            checksum=digest(archive)
            restore(dst,archive,checksum)
            require(snapshot(dst)==expected,"full schema comparison failed")
            login_probe(dst,password)
            require(inventory()==original,"migration inventory changed")
            require(seed_inventory()==seeds,"seed inventory changed")
            require(digest(fixture)==fixture_digest,"business fixture changed")
        return {"postgres_major":major,"scope":"full-schema-disposable","migration_count":len(original),"migration_inventory_sha256":hashlib.sha256(json.dumps(original,separators=(",",":")).encode()).hexdigest(),"seed_count":len(seeds),"seed_inventory_sha256":hashlib.sha256(json.dumps(seeds,separators=(",",":")).encode()).hexdigest(),"business_fixture_sha256":fixture_digest,"distinct_clusters":True,"reference_and_business_rows_equivalent":True,"nonempty_synthetic_business_verified":True,"configured_security_equivalent":True,"restricted_authenticated_login":True,"financial_gates_closed":True,"clusters_stopped":True,"operator_recovery_accepted":False,"production_ready":False}
    finally:
        require(not any(root.glob("*/data/postmaster.pid")),"cluster cleanup failed")
        shutil.rmtree(root)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir",required=True,type=Path)
    args=parser.parse_args()
    try:
        print(json.dumps(run(args.bin_dir),sort_keys=True))
    except Exception as exc:
        print("Full-schema rehearsal failed: "+type(exc).__name__)
        raise SystemExit(1)
