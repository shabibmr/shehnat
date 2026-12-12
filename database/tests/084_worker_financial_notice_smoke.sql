BEGIN;
DO $$ DECLARE e uuid;
BEGIN
 IF NOT has_function_privilege('shehnat_outbox_worker','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect financial notice ACL'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('withdrawal.unknown','withdrawal',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO e;
 IF EXISTS(SELECT 1 FROM public.outbox_claim_financial_notice(60) x WHERE x.id=e) OR public.outbox_dispatch_financial_notice(e,uuidv7()) THEN RAISE EXCEPTION 'unsupported event dispatched'; END IF;
END $$;
ROLLBACK;
