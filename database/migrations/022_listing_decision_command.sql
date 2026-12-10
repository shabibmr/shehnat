BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Listing-only decision command. Other subject types retain their own adapters.
CREATE FUNCTION listing_decide_review(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; l public.listings%ROWTYPE; lv public.listing_versions%ROWTYPE; s public.approval_workflow_steps%ROWTYPE;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid listing decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale listing review' USING ERRCODE='40001'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale listing revision' USING ERRCODE='40001'; END IF;
 -- Existing approval triggers remain authoritative for maker-checker, rule,
 -- market, exposure, eligibility, escrow and audit checks.
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason)
 VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id;
 RETURN jsonb_build_object('status',r.status,'version',r.version,'listingStatus',l.status,'listingVersion',l.version);
END $$;
REVOKE ALL ON FUNCTION listing_decide_review(uuid,uuid,integer,text,text) FROM PUBLIC;
COMMIT;
