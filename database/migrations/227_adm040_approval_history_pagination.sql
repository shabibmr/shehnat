BEGIN;

CREATE FUNCTION public.staff_approval_history(p_actor uuid,p_request uuid,p_before uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; items jsonb; before_at timestamptz;
BEGIN
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','manager_registration','listing_review');
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=CASE WHEN r.subject_type='listing_review' THEN 'listing.review' ELSE 'application.review' END) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND EXISTS(SELECT 1 FROM public.approval_workflow_steps WHERE id=r.current_step_id AND allow_owner_override))) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 -- Resolve the cursor within this authorized request and retain database timestamp precision.
 IF p_before IS NOT NULL THEN
  SELECT a.created_at INTO before_at FROM public.approval_actions a WHERE a.request_id=r.id AND a.id=p_before;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_history_cursor' USING ERRCODE='22023'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,step_id,actor_id,action,assignee_id,reason,created_at FROM public.approval_actions WHERE request_id=r.id AND (p_before IS NULL OR (created_at,id)<(before_at,p_before)) ORDER BY created_at DESC,id DESC LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'nextCursor',CASE WHEN jsonb_array_length(items)>100 THEN items->99->>'id' END,'status',r.status,'version',r.version);
END $$;

REVOKE ALL ON FUNCTION public.staff_approval_history(uuid,uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_approval_history(uuid,uuid,uuid) TO shehnat_api_staff_review;

-- Preserve the existing SQL command and response for callers without a cursor.
CREATE OR REPLACE FUNCTION public.staff_approval_history(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.staff_approval_history(p_actor,p_request,NULL::uuid)-'nextCursor';
$$;

COMMIT;
