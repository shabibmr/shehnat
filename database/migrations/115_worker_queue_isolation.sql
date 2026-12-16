BEGIN;
CREATE FUNCTION public.outbox_claim_registration(p_lease_seconds integer)
RETURNS TABLE(id uuid,event_type text,lease_token uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN RAISE EXCEPTION 'invalid lease' USING ERRCODE='22023'; END IF;
 WITH exhausted AS (
 SELECT e.id FROM public.outbox_events e WHERE e.aggregate_type='application' AND e.event_type IN ('kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened') AND e.status='processing' AND e.lease_until<=clock_timestamp() AND e.attempt_count>=8 ORDER BY e.id LIMIT 20 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='dead',lease_until=NULL,lease_token=NULL,last_error_code='lease_exhausted' FROM exhausted x WHERE e.id=x.id;
 RETURN QUERY WITH candidate AS (
 SELECT e.id FROM public.outbox_events e WHERE e.aggregate_type='application' AND e.event_type IN ('kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened') AND e.attempt_count<8 AND ((e.status IN ('pending','failed') AND e.available_at<=clock_timestamp()) OR (e.status='processing' AND e.lease_until<=clock_timestamp())) ORDER BY e.available_at,e.id LIMIT 1 FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='processing',attempt_count=e.attempt_count+1,lease_token=uuidv7(),lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds)
 FROM candidate x WHERE e.id=x.id RETURNING e.id,e.event_type,e.lease_token;
END $$;
CREATE FUNCTION public.deliver_registration_in_app(p_limit integer) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE n integer;
BEGIN
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 THEN RAISE EXCEPTION 'invalid limit' USING ERRCODE='22023'; END IF;
 WITH ready AS (
 SELECT x.id FROM public.notifications x JOIN public.users u ON u.id=x.recipient_user_id
 WHERE x.channel='in_app' AND x.template_code IN ('kyc.approved','kyc.rejected','kyc.returned','manager.approved','manager.rejected','manager.returned','registration.reopened') AND x.status IN ('pending','failed') AND x.available_at<=clock_timestamp() AND u.status='active'
 ORDER BY x.available_at,x.id LIMIT p_limit FOR UPDATE OF x SKIP LOCKED
 ) UPDATE public.notifications x SET status='delivered',delivered_at=clock_timestamp(),attempt_count=x.attempt_count+1,last_error_code=NULL FROM ready r WHERE x.id=r.id;
 GET DIAGNOSTICS n=ROW_COUNT; RETURN n;
END $$;
REVOKE ALL ON FUNCTION public.outbox_claim_registration(integer),public.deliver_registration_in_app(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_claim_registration(integer),public.deliver_registration_in_app(integer) TO shehnat_outbox_worker;
COMMIT;
