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

-- A complete metadata export for a bounded UTC interval. Reject oversized
-- requests rather than silently truncating. An export is itself auditable.
CREATE FUNCTION public.owner_audit_export(p_actor uuid,p_action text,p_entity_type text,p_entity_id uuid,p_from timestamptz,p_to timestamptz,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; export_time timestamptz:=statement_timestamp(); export_id uuid;
BEGIN
 -- Serialize with operator staff status changes and verify ownership afresh.
 PERFORM 1 FROM public.users WHERE id=p_actor AND account_type='staff' AND status='active' FOR SHARE;
 IF NOT FOUND OR NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_to IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_to) OR p_from>=p_to OR p_to-p_from>interval '31 days'
 OR (p_action IS NOT NULL AND length(p_action) NOT BETWEEN 1 AND 200)
 OR (p_entity_type IS NOT NULL AND length(p_entity_type) NOT BETWEEN 1 AND 100)
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid audit export' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
 SELECT a.id,a.actor_id,a.actor_kind,a.action,a.entity_type,a.entity_id,a.created_at FROM public.audit_logs a
 WHERE a.created_at>=p_from AND a.created_at<p_to
 AND (p_action IS NULL OR a.action=p_action) AND (p_entity_type IS NULL OR a.entity_type=p_entity_type)
 AND (p_entity_id IS NULL OR a.entity_id=p_entity_id)
 ORDER BY a.created_at DESC,a.id DESC LIMIT 1001) q;
 IF jsonb_array_length(items)>1000 THEN RAISE EXCEPTION 'audit export exceeds 1000 rows' USING ERRCODE='54000'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,details)
 VALUES(p_actor,'user','audit.export','audit_log',jsonb_build_object('action',p_action,'entityType',p_entity_type,'entityId',p_entity_id,'from',p_from,'to',p_to,'count',jsonb_array_length(items),'reason',btrim(p_reason)))
 RETURNING id INTO export_id;
 RETURN jsonb_build_object('exportId',export_id,'exportedAt',export_time,'count',jsonb_array_length(items),'items',items);
END $$;
REVOKE ALL ON FUNCTION public.owner_audit_export(uuid,text,text,uuid,timestamptz,timestamptz,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_audit_export(uuid,text,text,uuid,timestamptz,timestamptz,text) TO shehnat_api_staff_review;
COMMIT;
