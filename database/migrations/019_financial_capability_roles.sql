BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Capability roles only: no login, credentials or membership assigned by migration.
DO $$
BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='shehnat_financial_read') THEN
 CREATE ROLE shehnat_financial_read NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='shehnat_funding_commands') THEN
 CREATE ROLE shehnat_funding_commands NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('shehnat_financial_read','shehnat_funding_commands') AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)) THEN
 RAISE EXCEPTION 'unsafe existing financial capability role';
 END IF;
END $$;
GRANT USAGE ON SCHEMA public TO shehnat_financial_read,shehnat_funding_commands;
GRANT SELECT ON ledger_accounts,ledger_transactions,ledger_entries,ledger_balances,contributions,listing_capital_summary TO shehnat_financial_read;
GRANT EXECUTE ON FUNCTION fund_listing(uuid,uuid,text,bigint,text),execute_overdue_treasury(uuid,uuid) TO shehnat_funding_commands;
REVOKE ALL ON FUNCTION ledger_post(text,text,jsonb,text,text,uuid,uuid) FROM shehnat_financial_read,shehnat_funding_commands,PUBLIC;
REVOKE INSERT,UPDATE,DELETE,TRUNCATE ON ledger_accounts,ledger_transactions,ledger_entries,contributions,contribution_refunds,fund_holds,payment_requests,payment_transactions,payment_webhook_events,withdrawals,funding_requests,system_settings FROM shehnat_financial_read,shehnat_funding_commands,PUBLIC;
-- Fail if existing role memberships or ownership nevertheless confer unsafe access.
DO $$
DECLARE role_name text; rel text; priv text;
BEGIN
 FOREACH role_name IN ARRAY ARRAY['shehnat_financial_read','shehnat_funding_commands'] LOOP
 IF has_function_privilege(role_name,'public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_schema_privilege(role_name,'public','CREATE') THEN RAISE EXCEPTION 'unsafe financial role privilege: %',role_name; END IF;
 FOREACH rel IN ARRAY ARRAY['ledger_accounts','ledger_transactions','ledger_entries','contributions','contribution_refunds','fund_holds','payment_requests','payment_transactions','payment_webhook_events','withdrawals','funding_requests','system_settings'] LOOP
 FOREACH priv IN ARRAY ARRAY['INSERT','UPDATE','DELETE','TRUNCATE'] LOOP
 IF has_table_privilege(role_name,'public.'||rel,priv) THEN RAISE EXCEPTION 'unsafe financial role table privilege: % % %',role_name,rel,priv; END IF;
 END LOOP;
 END LOOP;
 IF EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname=role_name) THEN RAISE EXCEPTION 'unexpected capability role membership: %',role_name; END IF;
 END LOOP;
END $$;
COMMIT;
