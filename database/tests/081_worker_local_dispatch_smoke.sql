BEGIN;
DO $$
DECLARE e uuid;
BEGIN
 IF has_function_privilege('shehnat_outbox_worker','public.outbox_claim(integer,integer)','EXECUTE') OR NOT has_function_privilege('shehnat_outbox_worker','public.outbox_dispatch_local(uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.outbox_dispatch_local(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect dispatch ACL'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('unknown.test','listing',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO e;
 IF EXISTS(SELECT 1 FROM public.outbox_claim_local_dispatch(60) x WHERE x.id=e) THEN RAISE EXCEPTION 'unsupported event claimed'; END IF;
 IF public.outbox_dispatch_local(e,uuidv7()) THEN RAISE EXCEPTION 'unleased event dispatched'; END IF;
END $$;
ROLLBACK;
