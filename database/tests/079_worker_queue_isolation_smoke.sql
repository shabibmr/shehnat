BEGIN;
DO $$
DECLARE target uuid; known uuid; recipient uuid; notif uuid; ext uuid;
BEGIN
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('unknown.test','application',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO target;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('kyc.approved','application',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO known;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_claim_registration(60) x WHERE x.id=known) THEN RAISE EXCEPTION 'known event not claimed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='pending' AND attempt_count=0) THEN RAISE EXCEPTION 'unsupported event touched'; END IF;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','customer','active') RETURNING id INTO recipient;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,available_at) VALUES(recipient,'in_app','kyc.approved',uuidv7()::text,'2000-01-01') RETURNING id INTO notif;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,available_at) VALUES(recipient,'email','kyc.approved',uuidv7()::text,'2000-01-01') RETURNING id INTO ext;
 PERFORM public.deliver_registration_in_app(50);
 IF NOT EXISTS(SELECT 1 FROM public.notifications WHERE id=notif AND status='delivered' AND delivered_at IS NOT NULL) OR NOT EXISTS(SELECT 1 FROM public.notifications WHERE id=ext AND status='pending') THEN RAISE EXCEPTION 'incorrect channel delivery'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.deliver_registration_in_app(integer)','EXECUTE') THEN RAISE EXCEPTION 'worker API privilege leak'; END IF;
 -- A crashed eighth registration claim must move to dead, not be retried or delivered.
 UPDATE public.outbox_events SET attempt_count=8,lease_until=clock_timestamp()-interval '1 second' WHERE id=known;
 PERFORM public.outbox_claim_registration(60);
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=known AND status='dead' AND last_error_code='lease_exhausted' AND lease_token IS NULL AND lease_until IS NULL) THEN RAISE EXCEPTION 'registration exhausted lease not recovered'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='pending' AND attempt_count=0) THEN RAISE EXCEPTION 'recovery crossed event family'; END IF;
END $$;
ROLLBACK;
