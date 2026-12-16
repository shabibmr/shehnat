BEGIN;
DO $$ BEGIN
 IF NOT has_function_privilege('shehnat_report_processor','public.process_next_treasury_export()','EXECUTE') OR has_function_privilege('shehnat_report_processor','public.enqueue_treasury_export(uuid,uuid,date,date,text)','EXECUTE') OR has_table_privilege('shehnat_report_processor','public.treasury_export_jobs','SELECT,INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'processor ACL mismatch'; END IF;
END $$;
ROLLBACK;
