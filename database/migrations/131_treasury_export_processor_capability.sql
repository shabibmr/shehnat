BEGIN;
-- Provisional. Narrow capability only. No login, membership, scheduling or deployment.
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_report_processor') THEN
  CREATE ROLE shehnat_report_processor NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles r WHERE r.rolname='shehnat_report_processor' AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls OR EXISTS(SELECT 1 FROM pg_auth_members WHERE member=r.oid))) THEN RAISE EXCEPTION 'unsafe report processor role'; END IF;
END $$;
GRANT USAGE ON SCHEMA public TO shehnat_report_processor;
GRANT EXECUTE ON FUNCTION public.process_next_treasury_export() TO shehnat_report_processor;
DO $$ DECLARE role_id oid; BEGIN
 SELECT oid INTO STRICT role_id FROM pg_roles WHERE rolname='shehnat_report_processor';
 IF has_schema_privilege(role_id,'public','CREATE') OR EXISTS(SELECT 1 FROM pg_database WHERE datdba=role_id)
 OR EXISTS(SELECT 1 FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','f','S') AND
  (c.relowner=role_id OR CASE WHEN c.relkind='S' THEN has_sequence_privilege(role_id,c.oid,'USAGE,SELECT,UPDATE') ELSE has_table_privilege(role_id,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege(role_id,c.oid,'SELECT,INSERT,UPDATE') END))
 OR EXISTS(SELECT 1 FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND (p.proowner=role_id OR (p.prosecdef AND p.oid<>'public.process_next_treasury_export()'::regprocedure AND has_function_privilege(role_id,p.oid,'EXECUTE'))))
 THEN RAISE EXCEPTION 'report processor has unsafe privilege'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.process_next_treasury_export()','EXECUTE') THEN RAISE EXCEPTION 'processor exposed to API'; END IF;
END $$;
COMMIT;
