BEGIN;
-- Provisional. Bounded database-only report jobs, no external storage or automatic worker grant.
CREATE TABLE public.treasury_export_jobs(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 requested_by uuid NOT NULL REFERENCES public.users(id),
 request_key uuid NOT NULL,
 date_from date NOT NULL,date_until date NOT NULL,
 status_filter text CHECK(status_filter IN ('proposed','approved','rejected','executed','cancelled')),
 state text NOT NULL DEFAULT 'queued' CHECK(state IN ('queued','ready','failed','cancelled')),
 result jsonb CHECK(result IS NULL OR (jsonb_typeof(result)='object' AND octet_length(result::text)<=1048576)),
 error_code text CHECK(error_code IN ('access_revoked','window_too_large')),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 completed_at timestamptz,
 UNIQUE(requested_by,request_key),
 CHECK(date_until>date_from AND date_until-date_from<=366),
 CHECK((state='ready')=(result IS NOT NULL)),
 CHECK((state='failed')=(error_code IS NOT NULL)),
 CHECK((state='queued')=(completed_at IS NULL))
);
ALTER TABLE public.treasury_export_jobs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.treasury_export_jobs FROM PUBLIC;
CREATE INDEX ix_treasury_export_queue ON public.treasury_export_jobs(created_at,id) WHERE state='queued';
CREATE FUNCTION public.treasury_export_job_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'export deletion requires approved retention policy'; END IF;
 IF OLD.state<>'queued' OR NEW.state='queued' OR (to_jsonb(OLD)-'state'-'result'-'error_code'-'completed_at') IS DISTINCT FROM (to_jsonb(NEW)-'state'-'result'-'error_code'-'completed_at') THEN RAISE EXCEPTION 'invalid export transition'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_treasury_export_job BEFORE UPDATE OR DELETE ON public.treasury_export_jobs FOR EACH ROW EXECUTE FUNCTION public.treasury_export_job_guard();
CREATE FUNCTION public.treasury_export_job_metadata(j public.treasury_export_jobs) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('id',j.id,'state',j.state,'from',j.date_from::text,'until',j.date_until::text,'statusFilter',j.status_filter,'createdAt',j.created_at,'completedAt',j.completed_at,'errorCode',j.error_code)
$$;
CREATE FUNCTION public.enqueue_treasury_export(p_actor uuid,p_key uuid,p_from date,p_until date,p_status text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.treasury_export_jobs%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_key IS NULL OR p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 OR (p_status IS NOT NULL AND p_status NOT IN ('proposed','approved','rejected','executed','cancelled')) THEN RAISE EXCEPTION 'invalid export request' USING ERRCODE='22023'; END IF;
 -- Serialize enqueue quotas; no cleanup policy or unbounded persistence.
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required for export quota serialization' USING ERRCODE='25001'; END IF;
 PERFORM pg_advisory_xact_lock(73483216,24090);
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO j FROM public.treasury_export_jobs WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
  IF j.date_from<>p_from OR j.date_until<>p_until OR j.status_filter IS DISTINCT FROM p_status THEN RAISE EXCEPTION 'export idempotency conflict' USING ERRCODE='40001'; END IF;
 ELSE
  IF (SELECT count(*) FROM public.treasury_export_jobs)>=1000 OR (SELECT count(*) FROM public.treasury_export_jobs WHERE requested_by=p_actor)>=10 THEN RAISE EXCEPTION 'export capacity reached' USING ERRCODE='54000'; END IF;
  INSERT INTO public.treasury_export_jobs(requested_by,request_key,date_from,date_until,status_filter) VALUES(p_actor,p_key,p_from,p_until,p_status) RETURNING * INTO j;
 END IF;
 RETURN public.treasury_export_job_metadata(j);
END $$;
CREATE FUNCTION public.read_treasury_export_job(p_actor uuid,p_job uuid,p_download boolean) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.treasury_export_jobs%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO j FROM public.treasury_export_jobs WHERE id=p_job AND requested_by=p_actor;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_download IS TRUE THEN
  IF j.state<>'ready' THEN RAISE EXCEPTION 'export not ready' USING ERRCODE='40001'; END IF;
  RETURN j.result;
 END IF;
 RETURN public.treasury_export_job_metadata(j);
END $$;
CREATE FUNCTION public.cancel_treasury_export_job(p_actor uuid,p_job uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.treasury_export_jobs%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO j FROM public.treasury_export_jobs WHERE id=p_job AND requested_by=p_actor FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF j.state='queued' THEN UPDATE public.treasury_export_jobs SET state='cancelled',completed_at=clock_timestamp() WHERE id=j.id RETURNING * INTO j;
 ELSIF j.state<>'cancelled' THEN RAISE EXCEPTION 'export already completed' USING ERRCODE='40001'; END IF;
 RETURN public.treasury_export_job_metadata(j);
END $$;
CREATE FUNCTION public.process_next_treasury_export() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE j public.treasury_export_jobs%ROWTYPE; report jsonb;
BEGIN
 SELECT * INTO j FROM public.treasury_export_jobs WHERE state='queued' ORDER BY created_at,id LIMIT 1 FOR UPDATE SKIP LOCKED;
 IF NOT FOUND THEN RETURN NULL; END IF;
 BEGIN
  -- Authorization is rechecked at generation, not merely at enqueue.
  report:=public.staff_treasury_export(j.requested_by,j.date_from,j.date_until,j.status_filter);
  IF octet_length(report::text)>1048576 THEN RAISE EXCEPTION 'export too large' USING ERRCODE='54000'; END IF;
  UPDATE public.treasury_export_jobs SET state='ready',result=report,completed_at=clock_timestamp() WHERE id=j.id RETURNING * INTO j;
 EXCEPTION WHEN insufficient_privilege THEN
  UPDATE public.treasury_export_jobs SET state='failed',error_code='access_revoked',completed_at=clock_timestamp() WHERE id=j.id RETURNING * INTO j;
 WHEN program_limit_exceeded THEN
  UPDATE public.treasury_export_jobs SET state='failed',error_code='window_too_large',completed_at=clock_timestamp() WHERE id=j.id RETURNING * INTO j;
 END;
 RETURN jsonb_build_object('id',j.id,'state',j.state);
END $$;
REVOKE ALL ON FUNCTION public.treasury_export_job_metadata(public.treasury_export_jobs),public.enqueue_treasury_export(uuid,uuid,date,date,text),public.read_treasury_export_job(uuid,uuid,boolean),public.cancel_treasury_export_job(uuid,uuid),public.process_next_treasury_export(),public.treasury_export_job_guard() FROM PUBLIC;
-- Do not expose generation to API. No worker role or deployment is activated here.
GRANT EXECUTE ON FUNCTION public.enqueue_treasury_export(uuid,uuid,date,date,text),public.read_treasury_export_job(uuid,uuid,boolean),public.cancel_treasury_export_job(uuid,uuid) TO shehnat_api_trade;
COMMIT;
