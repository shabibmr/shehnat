BEGIN;
DO $$
BEGIN
 IF has_function_privilege('shehnat_api_trade','public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.audit_logs','INSERT') OR has_table_privilege('shehnat_api_trade','public.listings','UPDATE') OR NOT has_function_privilege('shehnat_api_trade','public.trade_read_review(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'unsafe trade runtime privilege'; END IF;
 BEGIN PERFORM public.trade_read_review(uuidv7(),uuidv7()); RAISE EXCEPTION 'unknown actor authorized'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
ROLLBACK;
