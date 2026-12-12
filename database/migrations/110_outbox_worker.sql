BEGIN;
-- Proposed identity 074; coordinate before integration. Never provision a login here.
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_outbox_worker') THEN
  CREATE ROLE shehnat_outbox_worker NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
END $$;
GRANT USAGE ON SCHEMA public TO shehnat_outbox_worker;
CREATE FUNCTION public.outbox_claim(p_limit integer,p_lease_seconds integer)
RETURNS TABLE(id uuid,event_type text,aggregate_type text,aggregate_id uuid,dedupe_key text,payload jsonb,attempt_count integer,lease_token uuid)
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 OR p_lease_seconds IS NULL OR p_lease_seconds NOT BETWEEN 10 AND 300 THEN RAISE EXCEPTION 'invalid claim' USING ERRCODE='22023'; END IF;
 -- Recover exhausted leases in a bounded batch. Never reclaim a live lease.
 WITH exhausted AS (
 SELECT e.id FROM public.outbox_events e WHERE e.status='processing' AND e.lease_until<=clock_timestamp() AND e.attempt_count>=8 ORDER BY e.lease_until,e.id LIMIT p_limit FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='dead',lease_until=NULL,lease_token=NULL,last_error_code='lease_exhausted' FROM exhausted x WHERE e.id=x.id;
 RETURN QUERY WITH candidates AS (
 SELECT e.id FROM public.outbox_events e WHERE e.attempt_count<8 AND ((e.status IN ('pending','failed') AND e.available_at<=clock_timestamp()) OR (e.status='processing' AND e.lease_until<=clock_timestamp()))
 ORDER BY e.available_at,e.id LIMIT p_limit FOR UPDATE SKIP LOCKED
 ) UPDATE public.outbox_events e SET status='processing',attempt_count=e.attempt_count+1,lease_token=uuidv7(),lease_until=clock_timestamp()+make_interval(secs=>p_lease_seconds)
 FROM candidates c WHERE e.id=c.id RETURNING e.id,e.event_type,e.aggregate_type,e.aggregate_id,e.dedupe_key,e.payload,e.attempt_count,e.lease_token;
END $$;
CREATE FUNCTION public.outbox_finish(p_id uuid,p_token uuid,p_success boolean,p_error text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE affected integer;
BEGIN
 IF p_id IS NULL OR p_token IS NULL OR p_success IS NULL OR (p_success AND p_error IS NOT NULL) OR (NOT p_success AND (p_error IS NULL OR p_error NOT IN ('unsupported_event','handler_failed','timeout'))) THEN RAISE EXCEPTION 'invalid completion' USING ERRCODE='22023'; END IF;
 UPDATE public.outbox_events e SET
 status=CASE WHEN p_success THEN 'published' WHEN e.attempt_count>=8 THEN 'dead' ELSE 'failed' END,
 published_at=CASE WHEN p_success THEN clock_timestamp() ELSE NULL END,
 last_error_code=CASE WHEN p_success THEN NULL ELSE p_error END,
 available_at=CASE WHEN p_success OR e.attempt_count>=8 THEN e.available_at ELSE clock_timestamp()+make_interval(secs=>least(3600,30*(1<<least(e.attempt_count-1,7)))) END,
 lease_until=NULL,lease_token=NULL
 WHERE e.id=p_id AND e.status='processing' AND e.lease_token=p_token AND e.lease_until>clock_timestamp();
 GET DIAGNOSTICS affected=ROW_COUNT; RETURN affected=1;
END $$;
REVOKE ALL ON FUNCTION public.outbox_claim(integer,integer),public.outbox_finish(uuid,uuid,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.outbox_claim(integer,integer),public.outbox_finish(uuid,uuid,boolean,text) TO shehnat_outbox_worker;
COMMIT;
