BEGIN;
-- Bounded owner-only metadata search. Never project raw details or request payloads.
CREATE FUNCTION public.owner_audit_search(p_actor uuid,p_action text,p_entity_type text,p_entity_id uuid,p_from timestamptz,p_to timestamptz,p_before_at timestamptz,p_before_id uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean; last_item jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
    OR (p_action IS NOT NULL AND length(p_action) NOT BETWEEN 1 AND 200)
    OR (p_entity_type IS NOT NULL AND length(p_entity_type) NOT BETWEEN 1 AND 100)
    OR (p_from IS NOT NULL AND p_to IS NOT NULL AND p_from>=p_to)
    OR (p_before_at IS NULL)<>(p_before_id IS NULL)
    OR (p_from IS NOT NULL AND NOT isfinite(p_from))
    OR (p_to IS NOT NULL AND NOT isfinite(p_to))
    OR (p_before_at IS NOT NULL AND NOT isfinite(p_before_at))
 THEN RAISE EXCEPTION 'invalid audit search' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO result FROM (
   SELECT a.id,a.actor_id,a.actor_kind,a.action,a.entity_type,a.entity_id,a.created_at
   FROM public.audit_logs a
   WHERE (p_action IS NULL OR a.action=p_action)
     AND (p_entity_type IS NULL OR a.entity_type=p_entity_type)
     AND (p_entity_id IS NULL OR a.entity_id=p_entity_id)
     AND (p_from IS NULL OR a.created_at>=p_from)
     AND (p_to IS NULL OR a.created_at<p_to)
     AND (p_before_at IS NULL OR (a.created_at,a.id)<(p_before_at,p_before_id))
   ORDER BY a.created_at DESC,a.id DESC LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 last_item:=items->(p_limit-1);
 RETURN jsonb_build_object('items',items,'hasMore',more,
   'nextCursor',CASE WHEN more THEN jsonb_build_object('createdAt',last_item->'created_at','id',last_item->'id') ELSE NULL END);
END $$;
CREATE INDEX ix_audit_search_cursor ON public.audit_logs(created_at DESC,id DESC);
REVOKE ALL ON FUNCTION public.owner_audit_search(uuid,text,text,uuid,timestamptz,timestamptz,timestamptz,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_audit_search(uuid,text,text,uuid,timestamptz,timestamptz,timestamptz,uuid,integer) TO shehnat_api_staff_review;
COMMIT;
