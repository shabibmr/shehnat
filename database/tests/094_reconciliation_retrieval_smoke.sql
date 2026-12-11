BEGIN;
DO $$ BEGIN
 IF has_function_privilege('shehnat_api_trade','public.list_reconciliation_diagnostics(uuid,uuid,integer)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.read_reconciliation_diagnostic(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'diagnostic history exposed'; END IF;
END $$;
ROLLBACK;
