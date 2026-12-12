BEGIN;
-- Candidate 140: scope staff comments to the same current assigned registration review as 037.
CREATE FUNCTION public.staff_comment_context(p_actor uuid,p_request uuid) RETURNS uuid
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; a public.applications%ROWTYPE; v public.application_versions%ROWTYPE; s public.approval_workflow_steps%ROWTYPE;
BEGIN
 IF p_actor IS NULL OR p_request IS NULL THEN RAISE EXCEPTION 'invalid comment scope' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review' FOR SHARE OF u,ur,ro,rp,pm;
 IF NOT FOUND THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','manager_registration') FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id FOR SHARE;
 IF r.status<>'pending' OR NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR SHARE;
 IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale_revision' USING ERRCODE='40001'; END IF;
 RETURN a.id;
END $$;
REVOKE ALL ON FUNCTION public.staff_comment_context(uuid,uuid) FROM PUBLIC;
CREATE INDEX ix_application_comment_cursor ON public.comments(application_id,id DESC) WHERE application_id IS NOT NULL;
CREATE FUNCTION public.list_staff_application_comments(p_actor uuid,p_request uuid,p_before uuid,p_limit integer,p_trace text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE aid uuid; items jsonb; next_id uuid;
BEGIN
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 OR p_trace IS NULL OR p_trace !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid comment page' USING ERRCODE='22023'; END IF;
 aid:=public.staff_comment_context(p_actor,p_request);
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'body',q.body,'visibility',q.visibility,'authoredByMe',q.author_id=p_actor,'createdAt',q.created_at) ORDER BY q.id DESC),'[]'::jsonb) INTO items
 FROM (SELECT c.id,c.body,c.visibility,c.author_id,c.created_at FROM public.comments c WHERE c.application_id=aid AND (p_before IS NULL OR c.id<p_before) ORDER BY c.id DESC LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','application.comments_view','application',aid,p_trace,jsonb_build_object('approvalRequestId',p_request));
 RETURN jsonb_build_object('items',items,'nextBefore',next_id);
END $$;
CREATE FUNCTION public.add_staff_application_comment(p_actor uuid,p_request uuid,p_version integer,p_visibility text,p_body text,p_key text,p_trace text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE aid uuid; recipient uuid; c public.comments%ROWTYPE; k public.idempotency_keys%ROWTYPE; h text; receipt jsonb;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_visibility IS NULL OR p_visibility NOT IN ('internal','participant') OR p_body IS NULL OR length(btrim(p_body)) NOT BETWEEN 1 AND 4000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR p_trace IS NULL OR p_trace !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid comment' USING ERRCODE='22023'; END IF;
 aid:=public.staff_comment_context(p_actor,p_request);
 IF NOT EXISTS(SELECT 1 FROM public.approval_requests WHERE id=p_request AND version=p_version) THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('staff-application-comment:'||p_actor::text||':'||p_key,0));
 h:=encode(sha256(convert_to(jsonb_build_array(p_request,aid,p_version,p_visibility,btrim(p_body))::text,'UTF8')),'hex');
 SELECT * INTO k FROM public.idempotency_keys WHERE actor_id=p_actor AND operation='staff.application.comment' AND key=p_key;
 IF FOUND THEN
  IF k.request_hash<>h OR k.status<>'completed' THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN k.response_body;
 END IF;
 SELECT u.id INTO recipient FROM public.applications a JOIN public.parties p ON p.id=a.party_id JOIN public.users u ON u.id=p.user_id
 WHERE a.id=aid AND p.status='active' AND u.status='active' AND u.account_type='customer' FOR SHARE OF p,u;
 IF NOT FOUND THEN RAISE EXCEPTION 'application unavailable' USING ERRCODE='40001'; END IF;
 INSERT INTO public.comments(application_id,author_id,visibility,body) VALUES(aid,p_actor,p_visibility,btrim(p_body)) RETURNING * INTO c;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','staff.application.comment','comment',c.id,p_trace,jsonb_build_object('applicationId',aid,'approvalRequestId',p_request,'visibility',p_visibility));
 IF p_visibility='participant' THEN
  INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(recipient,'in_app','application.comment','{}'::jsonb,'staff-comment:'||c.id::text,'delivered',clock_timestamp());
 END IF;
 receipt:=jsonb_build_object('id',c.id,'applicationId',aid,'visibility',c.visibility,'createdAt',c.created_at);
 INSERT INTO public.idempotency_keys(actor_id,operation,key,request_hash,status,response_status,response_body,completed_at)
 VALUES(p_actor,'staff.application.comment',p_key,h,'completed',200,receipt,clock_timestamp());
 RETURN receipt;
END $$;
REVOKE ALL ON FUNCTION public.list_staff_application_comments(uuid,uuid,uuid,integer,text),public.add_staff_application_comment(uuid,uuid,integer,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_staff_application_comments(uuid,uuid,uuid,integer,text),public.add_staff_application_comment(uuid,uuid,integer,text,text,text,text) TO shehnat_api_staff_review;
COMMIT;
