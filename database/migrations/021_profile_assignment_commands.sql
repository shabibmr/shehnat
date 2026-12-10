BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION iam_update_own_display_name(p_actor uuid,p_version integer,p_name text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE result jsonb; pid uuid;
BEGIN
 IF p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 1 AND 200 OR p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid profile update' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND pm.code='profile.own') THEN RAISE EXCEPTION 'profile access denied' USING ERRCODE='42501'; END IF;
 UPDATE public.parties SET display_name=btrim(p_name),version=version+1,updated_at=now() WHERE user_id=p_actor AND status='active' AND version=p_version RETURNING id,jsonb_build_object('id',id,'display_name',display_name,'version',version) INTO pid,result;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale profile version'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','profile.update','party',pid);
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION iam_update_own_display_name(uuid,integer,text) FROM PUBLIC;
CREATE FUNCTION approval_assign_request(p_actor uuid,p_request uuid,p_version integer,p_action text,p_assignee uuid,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; result jsonb;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('assign','unassign') OR (p_action='assign')<>(p_assignee IS NOT NULL) OR length(p_reason)>1000 THEN RAISE EXCEPTION 'invalid assignment' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'request not found' USING ERRCODE='P0002'; END IF;
 IF r.subject_type='treasury_funding' THEN RAISE EXCEPTION 'use treasury assignment workflow' USING ERRCODE='42501'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review') THEN RAISE EXCEPTION 'assignment forbidden' USING ERRCODE='42501'; END IF;
 IF r.subject_type='listing_review' AND NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='listing.review') THEN RAISE EXCEPTION 'listing assignment forbidden' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale assignment version'; END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_assignee,p_reason);
 SELECT jsonb_build_object('id',id,'status',status,'assigned_to',assigned_to,'version',version) INTO result FROM public.approval_requests WHERE id=r.id;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION approval_assign_request(uuid,uuid,integer,text,uuid,text) FROM PUBLIC;
COMMIT;
