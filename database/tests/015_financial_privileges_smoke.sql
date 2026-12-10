BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
BEGIN
 IF NOT has_table_privilege('shehnat_financial_read','public.ledger_balances','SELECT') THEN RAISE EXCEPTION 'financial read permission missing'; END IF;
 IF has_function_privilege('shehnat_financial_read','public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE') THEN RAISE EXCEPTION 'reader can execute funding'; END IF;
 IF NOT has_function_privilege('shehnat_funding_commands','public.fund_listing(uuid,uuid,text,bigint,text)','EXECUTE') OR NOT has_function_privilege('shehnat_funding_commands','public.execute_overdue_treasury(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'command capability missing'; END IF;
END $$;
SET LOCAL ROLE shehnat_financial_read;
SELECT count(*) FROM public.ledger_balances;
DO $$ BEGIN
 BEGIN
 DELETE FROM public.ledger_entries WHERE false;
 RAISE EXCEPTION 'direct ledger deletion unexpectedly permitted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
RESET ROLE;
SET LOCAL ROLE shehnat_funding_commands;
DO $$ BEGIN
 BEGIN
 PERFORM public.ledger_post('denied','denied','[]'::jsonb);
 RAISE EXCEPTION 'raw posting unexpectedly permitted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 BEGIN
 UPDATE public.system_settings SET value='true'::jsonb WHERE false;
 RAISE EXCEPTION 'direct settings modification unexpectedly permitted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
RESET ROLE;
ROLLBACK;
