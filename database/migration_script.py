#!/usr/bin/env python3
"""Generate (do not execute) a migration script for explicitly disposable test databases."""
import argparse
import json
import pathlib
import re
import sys
from migration_plan import inventory, plan
from migration_framing import validate_transaction_frame

def sql_literal(value):
    return "'" + value.replace("'", "''") + "'"

def render(directory, applied, database):
    if not re.fullmatch(r"shehnat_(?:ci|test|disposable)_[a-z0-9_]{1,40}", database):
        raise ValueError("only explicitly named disposable databases allowed")
    local = inventory(directory)
    actions = plan(local, applied)
    expected = json.dumps({r["filename"]: r["sha256"] for r in applied}, sort_keys=True)
    # The checked-in SQL is trusted code, not arbitrary user-provided input.
    chunks = [r"\set ON_ERROR_STOP on", "SET standard_conforming_strings=on;",
              "DO $guard$ BEGIN IF current_database() <> " + sql_literal(database) + " OR current_setting('server_version_num')::int < 170000 THEN RAISE EXCEPTION 'wrong disposable database'; END IF; END $guard$;",
              "SELECT pg_advisory_lock(73483216, 26001);",
              """BEGIN;
DO $guard$ BEGIN
 IF to_regclass('shehnat_migration.history') IS NULL THEN
  IF EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','v','m','S','f'))
     OR EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public')
  THEN RAISE EXCEPTION 'existing schema requires independently verified history'; END IF;
  CREATE SCHEMA shehnat_migration;
  REVOKE ALL ON SCHEMA shehnat_migration FROM PUBLIC;
  CREATE TABLE shehnat_migration.history(filename text PRIMARY KEY,sha256 text NOT NULL CHECK(sha256 ~ '^[0-9a-f]{64}$'),applied_at timestamptz NOT NULL DEFAULT clock_timestamp());
  REVOKE ALL ON shehnat_migration.history FROM PUBLIC;
  CREATE FUNCTION shehnat_migration.reject_history_mutation() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog AS $immutable$
  BEGIN RAISE EXCEPTION 'migration history is append-only' USING ERRCODE='55000'; END $immutable$;
  REVOKE ALL ON FUNCTION shehnat_migration.reject_history_mutation() FROM PUBLIC;
  CREATE TRIGGER immutable_history BEFORE UPDATE OR DELETE OR TRUNCATE ON shehnat_migration.history FOR EACH STATEMENT EXECUTE FUNCTION shehnat_migration.reject_history_mutation();
 END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace JOIN pg_roles r ON r.oid=c.relowner
 WHERE n.nspname='shehnat_migration' AND c.relname='history' AND c.relkind='r' AND r.rolname=current_user AND n.nspowner=c.relowner)
 OR EXISTS(SELECT 1 FROM pg_class c CROSS JOIN LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) a WHERE c.oid='shehnat_migration.history'::regclass AND a.grantee<>c.relowner AND a.privilege_type IN ('INSERT','UPDATE','DELETE','TRUNCATE','TRIGGER'))
 OR NOT EXISTS(SELECT 1 FROM pg_trigger t JOIN pg_proc p ON p.oid=t.tgfoid JOIN pg_namespace n ON n.oid=p.pronamespace WHERE t.tgrelid='shehnat_migration.history'::regclass AND t.tgname='immutable_history' AND t.tgenabled IN ('O','A') AND t.tgtype=58 AND n.nspname='shehnat_migration' AND p.proname='reject_history_mutation')
 THEN RAISE EXCEPTION 'untrusted or legacy migration history requires explicit reconciliation'; END IF;
END $guard$;""",
              "DO $guard$ BEGIN IF (SELECT coalesce(jsonb_object_agg(filename,sha256),'{}'::jsonb) FROM shehnat_migration.history) IS DISTINCT FROM " + sql_literal(expected) + "::jsonb THEN RAISE EXCEPTION 'applied history changed'; END IF; END $guard$;",
              "COMMIT;"]
    for item in actions["pending"]:
        name = item["filename"]
        raw = (pathlib.Path(directory) / name).read_bytes()
        import hashlib
        if hashlib.sha256(raw).hexdigest() != item["sha256"]:
            raise ValueError("migration changed during planning")
        source = raw.decode("utf-8")
        # Existing repository convention is outer BEGIN/COMMIT. Refuse deviations.
        # This is not a general SQL parser: trusted migration source review is required.
        if not re.match(r"\ABEGIN;\s", source) or not re.search(r"(?m)^COMMIT;\s*\Z", source) or re.search(r"(?m)^\s*\\", source):
            raise ValueError("unsupported migration framing: " + name)
        validate_transaction_frame(source, name)
        body = re.sub(r"(?m)^COMMIT;\s*\Z", "", source)
        chunks.extend([body, "INSERT INTO shehnat_migration.history(filename,sha256) VALUES ("+sql_literal(name)+","+sql_literal(item["sha256"])+");", "COMMIT;"])
    chunks.append("SELECT pg_advisory_unlock(73483216, 26001);")
    return "\n".join(chunks)+"\n"

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--migrations",type=pathlib.Path,default=pathlib.Path(__file__).parent/"migrations")
    p.add_argument("--applied",required=True,type=pathlib.Path)
    p.add_argument("--database",required=True)
    a=p.parse_args()
    try: print(render(a.migrations,json.loads(a.applied.read_text()),a.database),end="")
    except (ValueError,OSError) as exc:
        print("Script refused: "+str(exc),file=sys.stderr);return 1
    return 0

if __name__=="__main__":
    sys.exit(main())
