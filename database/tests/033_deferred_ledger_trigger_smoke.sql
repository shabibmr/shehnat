BEGIN;
DO $$
BEGIN
 IF (SELECT count(*) FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN ('ledger_assert_posted','ledger_assert_protected_balances') AND prosecdef)<>2 THEN RAISE EXCEPTION 'deferred ledger checks must run as definer'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.ledger_assert_posted()','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.ledger_assert_protected_balances()','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.ledger_accounts','UPDATE') OR has_any_column_privilege('shehnat_api_trade','public.ledger_accounts','UPDATE') THEN RAISE EXCEPTION 'unsafe runtime ledger privileges'; END IF;
END $$;
ROLLBACK;
