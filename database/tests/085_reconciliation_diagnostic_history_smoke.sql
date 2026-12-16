BEGIN;
DO $$ BEGIN
 IF has_function_privilege('shehnat_api_trade','public.import_reconciliation_diagnostic(uuid,text,text)','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.reconciliation_diagnostic_history','SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'diagnostic history exposed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.reconciliation_diagnostic_history'::regclass AND tgname='immutable_reconciliation_diagnostic' AND NOT tgisinternal) THEN RAISE EXCEPTION 'immutable history guard missing'; END IF;
END $$;
ROLLBACK;
