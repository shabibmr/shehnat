BEGIN;
-- Only version-bound registration submissions and listing review events.
-- Notifications describe historical events, not the current status. No external delivery.
CREATE FUNCTION public.outbox_claim_local_dispatch(p_lease_seconds integer)
RETURNS TABLE(id uuid,lease_token uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN RAISE EXCEPTION 'invalid lease' USING ERRCODE='22023'; END IF;
 WITH exhausted AS (
 SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='application' AND e.event_type IN ('kyc.submitted','manager.submitted')) OR (e.aggregate_type='listing' AND e.event_type IN ('listing.approved','listing.review_closed'))) AND e.status='processing' AND e.lease_until<=clock_timestamp() AND e.attempt_count>=8 ORDER BY e.id LIMIT 20 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='dead',lease_until=NULL,lease_token=NULL,last_error_code='lease_exhausted' FROM exhausted x WHERE e.id=x.id;
 RETURN QUERY WITH candidate AS (
 SELECT e.id FROM public.outbox_events e WHERE ((e.aggregate_type='application' AND e.event_type IN ('kyc.submitted','manager.submitted')) OR (e.aggregate_type='listing' AND e.event_type IN ('listing.approved','listing.review_closed'))) AND e.attempt_count<8 AND ((e.status IN ('pending','failed') AND e.available_at<=clock_timestamp()) OR (e.status='processing' AND e.lease_until<=clock_timestamp())) ORDER BY e.available_at,e.id LIMIT 1 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='processing',attempt_count=e.attempt_count+1,lease_token=uuidv7(),lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds)
 FROM candidate x WHERE e.id=x.id RETURNING e.id,e.lease_token;
END $$;
CREATE FUNCTION public.outbox_dispatch_local(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; recipient uuid; vid uuid; prefix text; suffix text; notification_key text; n public.notifications%ROWTYPE;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF e.aggregate_type='application' AND e.event_type IN ('kyc.submitted','manager.submitted') THEN prefix:=split_part(e.event_type,'.',1);suffix:='submitted';
 ELSIF e.aggregate_type='listing' AND e.event_type IN ('listing.approved','listing.review_closed') THEN prefix:='listing';suffix:=split_part(e.event_type,'.',2);
 ELSE RETURN false; END IF;
 IF split_part(e.dedupe_key,':',1)<>prefix OR split_part(e.dedupe_key,':',3)<>suffix THEN RETURN false; END IF;
 BEGIN vid:=split_part(e.dedupe_key,':',2)::uuid; EXCEPTION WHEN invalid_text_representation THEN RETURN false; END;
 IF e.dedupe_key<>prefix||':'||vid::text||':'||suffix THEN RETURN false; END IF;
 IF e.aggregate_type='application' THEN
 SELECT p.user_id INTO recipient FROM public.application_versions v JOIN public.applications a ON a.id=v.application_id JOIN public.parties p ON p.id=a.party_id JOIN public.users u ON u.id=p.user_id
 WHERE v.id=vid AND a.id=e.aggregate_id AND u.status='active' AND ((prefix='kyc' AND a.application_type='identity_kyc') OR (prefix='manager' AND a.application_type='manager_registration'));
 ELSE
 SELECT p.user_id INTO recipient FROM public.listing_versions v JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id JOIN public.users u ON u.id=p.user_id
 WHERE v.id=vid AND l.id=e.aggregate_id AND u.status='active';
 END IF;
 IF recipient IS NULL THEN RETURN false; END IF;
 notification_key:='outbox-local:'||e.id::text;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(recipient,'in_app',e.event_type,jsonb_build_object('entityId',e.aggregate_id,'versionId',vid),notification_key,'delivered',clock_timestamp())
 ON CONFLICT(dedupe_key) DO NOTHING;
 SELECT * INTO n FROM public.notifications WHERE dedupe_key=notification_key;
 IF NOT FOUND OR n.recipient_user_id<>recipient OR n.channel<>'in_app' OR n.template_code<>e.event_type OR n.status<>'delivered' OR n.payload IS DISTINCT FROM jsonb_build_object('entityId',e.aggregate_id,'versionId',vid) THEN RAISE EXCEPTION 'notification identity conflict' USING ERRCODE='23514'; END IF;
 -- If lease expires, roll back notification insert rather than committing a partial effect.
 IF NOT public.outbox_finish(p_id,p_token,true,NULL) THEN RAISE EXCEPTION 'lease expired during dispatch' USING ERRCODE='40001'; END IF;
 RETURN true;
END $$;
REVOKE ALL ON FUNCTION public.outbox_claim_local_dispatch(integer),public.outbox_dispatch_local(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_claim_local_dispatch(integer),public.outbox_dispatch_local(uuid,uuid) TO shehnat_outbox_worker;
-- The generic claim helper is not suitable for a partial worker.
REVOKE EXECUTE ON FUNCTION public.outbox_claim(integer,integer) FROM shehnat_outbox_worker;
COMMIT;
