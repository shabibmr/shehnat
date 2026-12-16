"""Offline, least-privilege capability-role manifest. Never imports logins or credentials."""
import json
import re

CAPABILITIES=frozenset({"shehnat_financial_read","shehnat_funding_commands","shehnat_api_onboarding","shehnat_api_staff_review","shehnat_api_trade"})
ATTRIBUTES={"login","inherit","superuser","createdb","createrole","replication","bypassrls"}

def role_manifest(connection, psql):
    query="""SELECT coalesce(jsonb_agg(jsonb_build_object('name',rolname,'login',rolcanlogin,'inherit',rolinherit,'superuser',rolsuper,'createdb',rolcreatedb,'createrole',rolcreaterole,'replication',rolreplication,'bypassrls',rolbypassrls,'memberships',(SELECT count(*) FROM pg_auth_members WHERE member=r.oid)) ORDER BY rolname),'[]'::jsonb) FROM pg_roles r WHERE rolname IN ('shehnat_financial_read','shehnat_funding_commands','shehnat_api_onboarding','shehnat_api_staff_review','shehnat_api_trade');"""
    return json.loads(psql(connection,query).stdout)

def render_role_preflight(rows):
    """Only recreate the exact known NOLOGIN capabilities on a reviewed disposable cluster.
    Migration grants remain the source of truth; no role memberships or LOGINs generated.
    """
    if not isinstance(rows,list): raise ValueError("invalid role manifest")
    seen=set()
    for row in rows:
        if not isinstance(row,dict) or set(row)!=(ATTRIBUTES|{"name","memberships"}): raise ValueError("invalid role record")
        name=row["name"]
        if name not in CAPABILITIES or name in seen: raise ValueError("unexpected capability identity")
        if any(row[k] is not False for k in ATTRIBUTES) or type(row["memberships"]) is not int or row["memberships"]!=0: raise ValueError("unsafe capability role")
        seen.add(name)
    if seen!=CAPABILITIES: raise ValueError("incomplete capability role manifest")
    blocks=["BEGIN;","DO $$ BEGIN IF current_database() !~ '^shehnat_(ci|test|disposable)_[a-z0-9_]{1,40}$' THEN RAISE EXCEPTION 'disposable target required'; END IF; END $$;"]
    for name in sorted(seen):
        blocks.append("DO $$ BEGIN IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='"+name+"') THEN CREATE ROLE "+name+" NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS; END IF; IF EXISTS(SELECT 1 FROM pg_roles r WHERE r.rolname='"+name+"' AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls OR EXISTS(SELECT 1 FROM pg_auth_members WHERE member=r.oid))) THEN RAISE EXCEPTION 'unsafe existing capability'; END IF; END $$;")
    return "\n".join(blocks+["COMMIT;"])+"\n"
