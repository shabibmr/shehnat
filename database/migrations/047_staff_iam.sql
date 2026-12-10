BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Shared predicates for the picker and assignment command. No public execution.
CREATE FUNCTION public.iam_reviewer_eligible(p_user uuid,p_request uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS (
 SELECT 1 FROM public.approval_requests r
 JOIN public.approval_workflow_steps s ON s.id=r.current_step_id
 JOIN public.approval_subjects sub ON sub.id=r.subject_id
 LEFT JOIN public.application_versions av ON av.id=sub.application_version_id
 LEFT JOIN public.listing_versions lv ON lv.id=sub.listing_version_id
 WHERE r.id=p_request AND r.status='pending' AND r.subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review')
 AND public.common_can_review(p_user,s.id)
 AND (NOT s.maker_checker OR (p_user IS DISTINCT FROM r.requested_by AND p_user IS DISTINCT FROM coalesce(av.submitted_by,lv.created_by)))
 AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND pm.code='application.review')
 AND (r.subject_type<>'listing_review' OR EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND pm.code='listing.review'))
 )
$$;
REVOKE ALL ON FUNCTION public.iam_reviewer_eligible(uuid,uuid) FROM PUBLIC;
CREATE FUNCTION public.iam_assignment_allowed(p_actor uuid,p_request uuid)
RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS (SELECT 1 FROM public.approval_requests r WHERE r.id=p_request AND public.iam_reviewer_eligible(p_actor,r.id)
 AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR public.common_is_owner(p_actor)))
$$;
REVOKE ALL ON FUNCTION public.iam_assignment_allowed(uuid,uuid) FROM PUBLIC;
CREATE FUNCTION public.staff_eligible_reviewers(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT public.iam_assignment_allowed(p_actor,p_request) THEN RAISE EXCEPTION 'assignment forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.email,q.id),'[]'::jsonb) INTO result FROM
 (SELECT u.id,u.email FROM public.users u WHERE public.iam_reviewer_eligible(u.id,p_request) ORDER BY u.email,u.id LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(result)>100 THEN result-100 ELSE result END,'hasMore',jsonb_array_length(result)>100);
END $$;
REVOKE ALL ON FUNCTION public.staff_eligible_reviewers(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_eligible_reviewers(uuid,uuid) TO shehnat_api_staff_review;
CREATE OR REPLACE FUNCTION approval_assign_request(p_actor uuid,p_request uuid,p_version integer,p_action text,p_assignee uuid,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; result jsonb;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('assign','unassign') OR (p_action='assign')<>(p_assignee IS NOT NULL) OR length(p_reason)>1000 THEN RAISE EXCEPTION 'invalid assignment' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'request not found' USING ERRCODE='P0002'; END IF;
 IF r.subject_type='treasury_funding' THEN RAISE EXCEPTION 'use treasury assignment workflow' USING ERRCODE='42501'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review') THEN RAISE EXCEPTION 'assignment forbidden' USING ERRCODE='42501'; END IF;
 IF r.subject_type='listing_review' AND NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='listing.review') THEN RAISE EXCEPTION 'listing assignment forbidden' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale assignment version'; END IF;
 IF NOT public.iam_assignment_allowed(p_actor,r.id) THEN RAISE EXCEPTION 'assignment forbidden' USING ERRCODE='42501'; END IF;
 IF p_action='assign' THEN
   PERFORM 1 FROM public.users WHERE id=p_assignee FOR SHARE;
   IF NOT public.iam_reviewer_eligible(p_assignee,r.id) THEN RAISE EXCEPTION 'assignee not eligible' USING ERRCODE='42501'; END IF;
 END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_assignee,p_reason);
 SELECT jsonb_build_object('id',id,'status',status,'assigned_to',assigned_to,'version',version) INTO result FROM public.approval_requests WHERE id=r.id;
 RETURN result;
END $$;

-- Operator-only provisioning and status control: deliberately not granted to API.
CREATE FUNCTION public.iam_provision_staff(p_actor uuid,p_issuer text,p_subject text,p_email text,p_role text,p_reason text)
RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE uid uuid; rid uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_issuer IS NULL OR p_issuer !~ '^https://securetoken[.]google[.]com/[a-z0-9-]+$' OR p_subject IS NULL OR length(p_subject) NOT BETWEEN 1 AND 128 OR p_email IS NULL OR length(btrim(p_email)) NOT BETWEEN 3 AND 254 OR position('@' IN p_email)=0 OR p_role IS NULL OR p_role NOT IN ('owner','reviewer','operations','finance') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid staff provisioning' USING ERRCODE='22023'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 INSERT INTO public.users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES(lower(btrim(p_email)),'!external-oidc-disabled','staff','active',p_issuer,p_subject) RETURNING id INTO uid;
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(uid,rid,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','staff.provision','user',uid,jsonb_build_object('role',p_role,'reason',btrim(p_reason)));
 RETURN uid;
END $$;
REVOKE ALL ON FUNCTION public.iam_provision_staff(uuid,text,text,text,text,text) FROM PUBLIC;
CREATE FUNCTION public.iam_set_staff_status(p_actor uuid,p_target uuid,p_version integer,p_status text,p_reason text)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE new_version integer; old_status text;
BEGIN
 -- Serialize operator status changes; owner targets are deliberately excluded.
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid status' USING ERRCODE='22023'; END IF;
 SELECT status INTO old_status FROM public.users WHERE id=p_target AND account_type='staff' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF old_status NOT IN ('active','suspended') OR old_status=p_status OR EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'status transition forbidden' USING ERRCODE='42501'; END IF;
 UPDATE public.users SET status=p_status,version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO new_version;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','staff.status','user',p_target,jsonb_build_object('from',old_status,'to',p_status,'reason',btrim(p_reason)));
 RETURN new_version;
END $$;
REVOKE ALL ON FUNCTION public.iam_set_staff_status(uuid,uuid,integer,text,text) FROM PUBLIC;
COMMIT;
