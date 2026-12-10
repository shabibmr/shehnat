BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION trade_record_market_assessment(p_actor uuid,p_request uuid,p_version integer,p_price bigint,p_assessment text,p_outcome text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; aid uuid; ver integer;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_price IS NULL OR p_price NOT BETWEEN 1 AND 999999999999999999 OR p_assessment IS NULL OR length(btrim(p_assessment)) NOT BETWEEN 1 AND 2000 OR p_outcome IS NULL OR p_outcome NOT IN ('acceptable','unacceptable','review') THEN RAISE EXCEPTION 'invalid_assessment' USING ERRCODE='22023'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.approve') OR NOT coalesce(public.common_can_review(p_actor,s.id),false) OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT (coalesce(public.common_is_owner(p_actor),false) AND s.allow_owner_override)) OR p_actor=ar.requested_by THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 IF ar.status<>'pending' THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 IF ar.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 INSERT INTO public.listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES(lv.id,p_actor,p_price,p_assessment,p_outcome) RETURNING id INTO aid;
 UPDATE public.approval_requests SET version=version+1 WHERE id=ar.id RETURNING version INTO ver;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.assessment','listing_market_assessment',aid);
 RETURN jsonb_build_object('id',aid,'version',ver);
END $$;
REVOKE ALL ON FUNCTION trade_record_market_assessment(uuid,uuid,integer,bigint,text,text) FROM PUBLIC;
COMMIT;
