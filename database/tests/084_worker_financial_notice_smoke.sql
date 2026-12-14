BEGIN;
DO $$ DECLARE e uuid; f uuid; token uuid;
BEGIN
 IF NOT has_function_privilege('shehnat_outbox_worker','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect financial notice ACL'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('withdrawal.unknown','withdrawal',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO e;
 IF EXISTS(SELECT 1 FROM public.outbox_claim_financial_notice(60) x WHERE x.id=e) OR public.outbox_dispatch_financial_notice(e,uuidv7()) THEN RAISE EXCEPTION 'unsupported event dispatched'; END IF;
 -- A malformed funding event must never manufacture a financial notice.
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload,available_at)
 VALUES('listing.funded','listing',uuidv7(),uuidv7()::text,'{}','1900-01-01') RETURNING id INTO f;
 SELECT x.lease_token INTO token FROM public.outbox_claim_financial_notice(60) x WHERE x.id=f;
 IF token IS NULL THEN RAISE EXCEPTION 'financial test claim missing'; END IF;
 IF public.outbox_dispatch_financial_notice(f,token) THEN RAISE EXCEPTION 'malformed funding event published'; END IF;
 IF EXISTS(SELECT 1 FROM public.notifications WHERE dedupe_key='outbox-financial:'||f::text) THEN RAISE EXCEPTION 'malformed financial notice created'; END IF;
 IF NOT public.outbox_finish(f,token,false,'handler_failed') THEN RAISE EXCEPTION 'financial retry rejected'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=f AND status='failed' AND published_at IS NULL) THEN RAISE EXCEPTION 'financial failure not persisted'; END IF;
END $$;
ROLLBACK;
