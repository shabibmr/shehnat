BEGIN;
-- Staff name is explicitly entered by an authorized operator, not inferred from email.
ALTER TABLE public.users ADD COLUMN staff_display_name varchar(200);
ALTER TABLE public.users ADD CONSTRAINT staff_display_name_scope CHECK
 (staff_display_name IS NULL OR (account_type='staff' AND length(btrim(staff_display_name)) BETWEEN 1 AND 200));
CREATE FUNCTION public.staff_self_identity(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 SELECT jsonb_build_object('id',u.id,'email',u.email,'displayName',u.staff_display_name,
 'roles',coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb))
 INTO result FROM public.users u WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 RETURN result;
END $$;
CREATE FUNCTION public.owner_staff_directory(p_actor uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO result FROM (
 SELECT u.id,u.email,u.staff_display_name AS display_name,u.status,u.version,
 coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb) AS roles
 FROM public.users u WHERE u.account_type='staff' AND (p_after IS NULL OR u.id>p_after)
 ORDER BY u.id LIMIT (p_limit+1)) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
-- Keep existing 047 management writes operator-only; no API privilege widening.
CREATE FUNCTION public.iam_set_staff_display_name(p_actor uuid,p_target uuid,p_version integer,p_name text,p_reason text)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid name command' USING ERRCODE='22023'; END IF;
 UPDATE public.users SET staff_display_name=btrim(p_name),version=version+1,updated_at=now()
 WHERE id=p_target AND account_type='staff' AND version=p_version RETURNING version INTO v;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','staff.display_name','user',p_target,jsonb_build_object('reason',btrim(p_reason),'version',v));
 RETURN v;
END $$;
CREATE FUNCTION public.iam_change_staff_role(p_actor uuid,p_target uuid,p_version integer,p_role text,p_grant boolean,p_reason text)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rid uuid; v integer; affected integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_role IS NULL OR p_role NOT IN ('reviewer','operations','finance') OR p_grant IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid role command' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users WHERE id=p_target AND account_type='staff' AND status='active' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'owner target forbidden' USING ERRCODE='42501'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 IF p_grant THEN
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(p_target,rid,p_actor) ON CONFLICT DO NOTHING;
 ELSE
 -- Prevent leaving an active staff account without an active role.
 IF NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND ur.role_id<>rid) THEN RAISE EXCEPTION 'last role cannot be revoked' USING ERRCODE='42501'; END IF;
 UPDATE public.user_roles SET revoked_at=now(),revoked_by=p_actor WHERE user_id=p_target AND role_id=rid AND revoked_at IS NULL;
 END IF;
 GET DIAGNOSTICS affected=ROW_COUNT;
 IF affected<>1 THEN RAISE EXCEPTION 'role already in requested state' USING ERRCODE='40001'; END IF;
 UPDATE public.users SET version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO v;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',CASE WHEN p_grant THEN 'staff.role.grant' ELSE 'staff.role.revoke' END,'user',p_target,jsonb_build_object('role',p_role,'reason',btrim(p_reason),'version',v));
 RETURN v;
END $$;
REVOKE ALL ON FUNCTION public.staff_self_identity(uuid),public.owner_staff_directory(uuid,uuid,integer),public.iam_set_staff_display_name(uuid,uuid,integer,text,text),public.iam_change_staff_role(uuid,uuid,integer,text,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_self_identity(uuid),public.owner_staff_directory(uuid,uuid,integer) TO shehnat_api_staff_review;

-- Narrow owner UI capability. Existing provisioning and underlying operator commands
-- remain ungranted. No owner-role grant, self-change or arbitrary OIDC binding.
CREATE FUNCTION public.owner_staff_manage(p_actor uuid,p_target uuid,p_version integer,p_action text,p_value text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v integer; target_status text;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_action IS NULL OR p_value IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid staff command' USING ERRCODE='22023'; END IF;
 SELECT status INTO target_status FROM public.users WHERE id=p_target AND account_type='staff' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'owner target forbidden' USING ERRCODE='42501'; END IF;
 -- Do not strand pending reviews. Assignment commands also lock the target user.
 IF (p_action='revoke_role' OR (p_action='status' AND p_value='suspended')) AND EXISTS(SELECT 1 FROM public.approval_requests WHERE assigned_to=p_target AND status='pending') THEN
 RAISE EXCEPTION 'staff has pending assignments' USING ERRCODE='23514';
 END IF;
 IF p_action='display_name' THEN v:=public.iam_set_staff_display_name(p_actor,p_target,p_version,p_value,p_reason);
 ELSIF p_action='status' AND p_value IN ('active','suspended') THEN
   IF p_value='active' AND NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=p_target AND ur.revoked_at IS NULL) THEN RAISE EXCEPTION 'no active staff role' USING ERRCODE='23514'; END IF;
   v:=public.iam_set_staff_status(p_actor,p_target,p_version,p_value,p_reason);
 ELSIF p_action IN ('grant_role','revoke_role') THEN v:=public.iam_change_staff_role(p_actor,p_target,p_version,p_value,p_action='grant_role',p_reason);
 ELSE RAISE EXCEPTION 'invalid staff command' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('id',p_target,'version',v);
END $$;
REVOKE ALL ON FUNCTION public.owner_staff_manage(uuid,uuid,integer,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_staff_manage(uuid,uuid,integer,text,text,text) TO shehnat_api_staff_review;

-- Treasury assignment uses a separate command from migration 047. Its
-- original eligibility check did not lock the assignee. Serialize that path
-- with owner_staff_manage's target-user lock and recheck after any wait.
-- Keep the original treasury command and approval validation authoritative.
CREATE FUNCTION public.admin_lock_treasury_assignee()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $treasury_assignee$
DECLARE request_step uuid; requester uuid;
BEGIN
 SELECT r.current_step_id,r.requested_by INTO request_step,requester
 FROM public.approval_requests r WHERE r.id=NEW.request_id AND r.subject_type='treasury_funding';
 IF NOT FOUND THEN RETURN NEW; END IF;
 PERFORM 1 FROM public.users WHERE id=NEW.assignee_id AND account_type='staff' AND status='active' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'treasury assignee not active' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(NEW.assignee_id);
 IF NEW.assignee_id=requester OR NOT public.common_can_review(NEW.assignee_id,request_step) THEN
  RAISE EXCEPTION 'treasury assignee not eligible' USING ERRCODE='42501';
 END IF;
 RETURN NEW;
END $treasury_assignee$;
REVOKE ALL ON FUNCTION public.admin_lock_treasury_assignee() FROM PUBLIC;
CREATE TRIGGER admin_lock_treasury_assignee BEFORE INSERT ON public.approval_actions
FOR EACH ROW WHEN (NEW.action='assign' AND NEW.assignee_id IS NOT NULL)
EXECUTE FUNCTION public.admin_lock_treasury_assignee();

-- Complete the existing verified-identity operator procedure atomically.
-- Never grant this command to the HTTP runtime, or accept identity claims
-- supplied by an arbitrary browser. The operator verifies the realm and UID.
CREATE FUNCTION public.iam_provision_named_staff(p_actor uuid,p_issuer text,p_subject text,p_email text,p_role text,p_name text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE uid uuid; v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid staff name' USING ERRCODE='22023'; END IF;
 uid:=public.iam_provision_staff(p_actor,p_issuer,p_subject,p_email,p_role,p_reason);
 v:=public.iam_set_staff_display_name(p_actor,uid,1,p_name,p_reason);
 RETURN jsonb_build_object('id',uid,'version',v);
END $$;
REVOKE ALL ON FUNCTION public.iam_provision_named_staff(uuid,text,text,text,text,text,text) FROM PUBLIC;
COMMIT;
