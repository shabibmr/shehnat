BEGIN;
-- Provisional identity. Metadata only; no job payload in discovery.
CREATE FUNCTION public.list_treasury_export_jobs(p_actor uuid,p_before uuid,p_limit integer,p_state text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; next_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 OR (p_state IS NOT NULL AND p_state NOT IN ('queued','ready','failed','cancelled')) THEN RAISE EXCEPTION 'invalid export page' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(public.treasury_export_job_metadata(j.job) ORDER BY j.id DESC),'[]'::jsonb) INTO items
 FROM (SELECT x AS job,x.id FROM public.treasury_export_jobs x WHERE x.requested_by=p_actor AND (p_before IS NULL OR x.id<p_before) AND (p_state IS NULL OR x.state=p_state) ORDER BY x.id DESC LIMIT p_limit+1) j;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextBefore',next_id);
END $$;
REVOKE ALL ON FUNCTION public.list_treasury_export_jobs(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_treasury_export_jobs(uuid,uuid,integer,text) TO shehnat_api_trade;
COMMIT;
