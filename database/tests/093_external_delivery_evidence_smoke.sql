BEGIN;
DO $$ BEGIN
 IF has_table_privilege('shehnat_outbox_worker','public.external_notification_consent_events','SELECT,INSERT,UPDATE,DELETE') OR has_table_privilege('shehnat_outbox_worker','public.external_notification_delivery_observations','SELECT,INSERT,UPDATE,DELETE') OR has_function_privilege('shehnat_outbox_worker','public.external_notification_recovery_context(uuid,text)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.external_notification_recovery_context(uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'external delivery evidence exposed'; END IF;
END $$;
ROLLBACK;
