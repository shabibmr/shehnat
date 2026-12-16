BEGIN;
DO $$ DECLARE e uuid;
BEGIN
 IF (SELECT count(*) FROM pg_trigger WHERE tgname IN ('domain_notice_shipment','domain_notice_expense','domain_notice_withdrawal','domain_notice_refund') AND NOT tgisinternal)<>4 THEN RAISE EXCEPTION 'event producer missing'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.outbox_dispatch_domain_notice(uuid,uuid)','EXECUTE') OR NOT has_function_privilege('shehnat_outbox_worker','public.outbox_dispatch_domain_notice(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'invalid domain notice ACL'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('withdrawal.processing','withdrawal',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO e;
 IF EXISTS(SELECT 1 FROM public.outbox_claim_domain_notice(60) WHERE id=e) OR public.outbox_dispatch_domain_notice(e,uuidv7()) THEN RAISE EXCEPTION 'unsupported payout event dispatched'; END IF;
END $$;
ROLLBACK;
