BEGIN;
-- Preserve the existing 037 queue's authorization and assignment scope.
-- Cursor timestamps are exact PostgreSQL values; clients must treat them as opaque.
CREATE FUNCTION public.staff_approval_queue_page(p_actor uuid,p_type text,p_assignment text,p_after_at timestamptz,p_after_id uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE can_listing boolean; is_owner boolean; result jsonb; items jsonb; more boolean; last_item jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_assignment IS NULL OR p_assignment NOT IN ('all','mine','unassigned','other')
 OR (p_type IS NOT NULL AND p_type NOT IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review','treasury_funding'))
 OR (p_after_at IS NULL)<>(p_after_id IS NULL) OR (p_after_at IS NOT NULL AND NOT isfinite(p_after_at))
 THEN RAISE EXCEPTION 'invalid queue filter' USING ERRCODE='22023'; END IF;
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='listing.review') INTO can_listing;
 is_owner:=public.common_is_owner(p_actor);
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.requested_at,q.id),'[]'::jsonb) INTO result FROM (
 SELECT r.id,r.subject_type,r.status,r.current_step_id,r.assigned_to,r.version,r.requested_at,
   s.name AS step_name,coalesce(ap.display_name,lp.display_name) AS applicant_name
 FROM public.approval_requests r
 JOIN public.approval_workflow_steps s ON s.id=r.current_step_id
 JOIN public.approval_subjects sub ON sub.id=r.subject_id
 LEFT JOIN public.application_versions av ON av.id=sub.application_version_id
 LEFT JOIN public.applications a ON a.id=av.application_id
 LEFT JOIN public.parties ap ON ap.id=a.party_id
 LEFT JOIN public.listing_versions lv ON lv.id=sub.listing_version_id
 LEFT JOIN public.listings l ON l.id=lv.listing_id
 LEFT JOIN public.parties lp ON lp.id=l.manager_party_id
 WHERE r.status='pending' AND (r.subject_type<>'listing_review' OR can_listing)
 AND public.common_can_review(p_actor,r.current_step_id)
 AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR is_owner)
 AND (p_type IS NULL OR r.subject_type=p_type)
 AND (p_assignment='all' OR (p_assignment='mine' AND r.assigned_to=p_actor)
 OR (p_assignment='unassigned' AND r.assigned_to IS NULL)
 OR (p_assignment='other' AND r.assigned_to IS NOT NULL AND r.assigned_to<>p_actor))
 AND (p_after_at IS NULL OR (r.requested_at,r.id)>(p_after_at,p_after_id))
 ORDER BY r.requested_at,r.id LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 last_item:=items->(p_limit-1);
 RETURN jsonb_build_object('items',items,'hasMore',more,
 'nextCursor',CASE WHEN more THEN jsonb_build_object('requestedAt',last_item->'requested_at','id',last_item->'id') ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.staff_approval_queue_page(uuid,text,text,timestamptz,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_approval_queue_page(uuid,text,text,timestamptz,uuid,integer) TO shehnat_api_staff_review;
COMMIT;
