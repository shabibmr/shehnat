BEGIN;
DO $$ BEGIN
 IF has_table_privilege('shehnat_api_trade','public.payment_diagnostic_evidence','SELECT,INSERT,UPDATE,DELETE') OR has_function_privilege('shehnat_api_trade','public.import_payment_diagnostic(uuid,text,text,text,text,bigint,bigint,text,text)','EXECUTE') THEN RAISE EXCEPTION 'payment evidence exposed'; END IF;
END $$;
ROLLBACK;
