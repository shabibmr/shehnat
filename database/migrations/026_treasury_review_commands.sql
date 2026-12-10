BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION treasury_require_permission(p_actor uuid) RETURNS void LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public AS $$
BEGIN
 IF p_actor IS NULL OR NOT public.treasury_staff(p_actor) OR NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='treasury.manage') THEN RAISE EXCEPTION 'treasury permission required' USING ERRCODE='42501'; END IF;
END $$;
REVOKE ALL ON FUNCTION treasury_require_permission(uuid) FROM PUBLIC;
CREATE FUNCTION treasury_propose_overdue(p_actor uuid,p_listing uuid,p_amount bigint,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE lv uuid; w uuid; step uuid; fid uuid; sid uuid; rid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_listing IS NULL OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000 OR p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid treasury proposal' USING ERRCODE='22023'; END IF;
 SELECT approved_version_id INTO lv FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF lv IS NULL THEN RAISE EXCEPTION 'listing not found' USING ERRCODE='P0002'; END IF;
 PERFORM public.treasury_validate_overdue(p_listing,lv,p_amount);
 SELECT wf.id,s.id INTO w,step FROM public.approval_workflows wf JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=wf.id ORDER BY sequence_no LIMIT 1)s ON true WHERE wf.code='treasury_funding' AND wf.subject_type='treasury_funding' AND wf.status='published';
 IF w IS NULL THEN RAISE EXCEPTION 'treasury workflow unavailable' USING ERRCODE='55000'; END IF;
 INSERT INTO public.funding_requests(listing_id,listing_version_id,request_type,amount_cents,reason,requested_by) VALUES(p_listing,lv,'overdue_fill',p_amount,btrim(p_reason),p_actor) RETURNING id INTO fid;
 INSERT INTO public.approval_subjects(subject_type,funding_request_id) VALUES('treasury_funding',fid) RETURNING id INTO sid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(sid,'treasury_funding',w,p_actor,step) RETURNING id INTO rid;
 UPDATE public.funding_requests SET approval_request_id=rid WHERE id=fid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','treasury.request','funding_request',fid);
 RETURN jsonb_build_object('id',fid,'approvalRequestId',rid,'status','proposed');
END $$;
REVOKE ALL ON FUNCTION treasury_propose_overdue(uuid,uuid,bigint,text) FROM PUBLIC;
CREATE FUNCTION treasury_review_request(p_actor uuid,p_request uuid,p_version integer,p_action text,p_assignee uuid,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_version IS NULL OR p_version<1 OR p_action IS NULL OR p_action NOT IN ('assign','unassign','approve','reject','return') OR (p_action='assign')<>(p_assignee IS NOT NULL) OR length(p_reason)>1000 OR (p_action IN ('reject','return') AND nullif(btrim(p_reason),'') IS NULL) THEN RAISE EXCEPTION 'invalid treasury action' USING ERRCODE='22023'; END IF;
 SELECT ar.* INTO r FROM public.approval_requests ar JOIN public.funding_requests f ON f.approval_request_id=ar.id WHERE f.id=p_request AND f.request_type='overdue_fill' AND ar.subject_type='treasury_funding' FOR UPDATE OF ar;
 IF NOT FOUND THEN RAISE EXCEPTION 'treasury request not found' USING ERRCODE='P0002'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale treasury version' USING ERRCODE='40001'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR p_actor=r.requested_by THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 IF p_action='assign' THEN PERFORM public.treasury_require_permission(p_assignee); IF p_assignee=r.requested_by THEN RAISE EXCEPTION 'maker cannot be assignee' USING ERRCODE='42501'; END IF; END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_assignee,p_reason);
 SELECT jsonb_build_object('status',f.status,'version',ar.version,'assigned_to',ar.assigned_to) INTO result FROM public.funding_requests f JOIN public.approval_requests ar ON ar.id=f.approval_request_id WHERE f.id=p_request;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION treasury_review_request(uuid,uuid,integer,text,uuid,text) FROM PUBLIC;
COMMIT;
