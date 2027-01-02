BEGIN;
-- ADW-055 phase 3: staff managers. The owner, and anyone whose custom role ticks
-- "Manage staff", handles staff and roles. A staff manager only reaches people and
-- roles whose access is within their own, and never anything that approves, moves
-- money or runs Shipments. Those stay with the owner.

-- Every built-in role is for the owner to handle, and so is a custom role with any
-- tick outside this list. A permission added later is owner-handled until listed here.
CREATE FUNCTION public.staff_owner_handled_role(p_role uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.roles r WHERE r.id=p_role AND (r.is_system OR EXISTS(SELECT 1 FROM public.role_permissions rp
  JOIN public.permissions pm ON pm.id=rp.permission_id WHERE rp.role_id=r.id AND pm.code NOT IN ('application.review','listing.review','staff.manage'))))
$$;
CREATE FUNCTION public.staff_owner_handled(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND public.staff_owner_handled_role(ur.role_id))
$$;
CREATE FUNCTION public.staff_ticks(p_user uuid) RETURNS text[]
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce(array_agg(DISTINCT pm.code::text),'{}') FROM public.user_roles ur JOIN public.role_permissions rp ON rp.role_id=ur.role_id
  JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL
$$;
-- Manage staff never counts together with owner-handled access, however it was given.
CREATE FUNCTION public.staff_is_manager(p_actor uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.staff_custom_role_grants(p_actor,'staff.manage') AND NOT public.staff_owner_handled(p_actor)
$$;
-- May this person change that staff member? The owner keeps the existing rules.
CREATE FUNCTION public.staff_may_manage(p_actor uuid,p_target uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.common_is_owner(p_actor) OR (p_actor IS DISTINCT FROM p_target AND public.staff_is_manager(p_actor)
  AND NOT public.staff_owner_handled(p_target) AND public.staff_ticks(p_target) <@ public.staff_ticks(p_actor))
$$;
-- May this person give or take that role? A manager never touches a role they hold.
CREATE FUNCTION public.staff_may_assign(p_actor uuid,p_role uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.common_is_owner(p_actor) OR (public.staff_is_manager(p_actor) AND NOT public.staff_owner_handled_role(p_role)
  AND NOT EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.user_id=p_actor AND ur.role_id=p_role AND ur.revoked_at IS NULL)
  AND NOT EXISTS(SELECT 1 FROM public.role_permissions rp JOIN public.permissions pm ON pm.id=rp.permission_id
   WHERE rp.role_id=p_role AND NOT pm.code=ANY(public.staff_ticks(p_actor))))
$$;
-- May this person edit the role itself? Editing changes every holder, so all must be manageable.
CREATE FUNCTION public.staff_may_edit_role(p_actor uuid,p_role uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.roles r WHERE r.id=p_role AND NOT r.is_system) AND public.staff_may_assign(p_actor,p_role)
  AND NOT EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.role_id=p_role AND ur.revoked_at IS NULL AND NOT public.staff_may_manage(p_actor,ur.user_id))
$$;
-- The one combination nobody but the owner may hold.
CREATE FUNCTION public.staff_mixes_manage(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT 'staff.manage'=ANY(public.staff_ticks(p_user)) AND public.staff_owner_handled(p_user)
  AND NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_user AND ur.revoked_at IS NULL AND r.code='owner')
$$;
REVOKE ALL ON FUNCTION public.staff_owner_handled_role(uuid),public.staff_owner_handled(uuid),public.staff_ticks(uuid),public.staff_is_manager(uuid),
 public.staff_may_manage(uuid,uuid),public.staff_may_assign(uuid,uuid),public.staff_may_edit_role(uuid,uuid),public.staff_mixes_manage(uuid) FROM PUBLIC;

-- Each function below is its latest definition with only the owner check widened.
CREATE OR REPLACE FUNCTION public.iam_set_staff_status(p_actor uuid,p_target uuid,p_version integer,p_status text,p_reason text)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE new_version integer; old_status text;
BEGIN
 -- Serialize operator status changes; owner targets are deliberately excluded.
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.staff_may_manage(p_actor,p_target) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid status' USING ERRCODE='22023'; END IF;
 SELECT status INTO old_status FROM public.users WHERE id=p_target AND account_type='staff' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF old_status NOT IN ('active','suspended') OR old_status=p_status OR EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'status transition forbidden' USING ERRCODE='42501'; END IF;
 UPDATE public.users SET status=p_status,version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO new_version;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','staff.status','user',p_target,jsonb_build_object('from',old_status,'to',p_status,'reason',btrim(p_reason)));
 RETURN new_version;
END $$;
CREATE OR REPLACE FUNCTION public.iam_set_staff_display_name(p_actor uuid,p_target uuid,p_version integer,p_name text,p_reason text)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.staff_may_manage(p_actor,p_target) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid name command' USING ERRCODE='22023'; END IF;
 UPDATE public.users SET staff_display_name=btrim(p_name),version=version+1,updated_at=now()
 WHERE id=p_target AND account_type='staff' AND version=p_version RETURNING version INTO v;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','staff.display_name','user',p_target,jsonb_build_object('reason',btrim(p_reason),'version',v));
 RETURN v;
END $$;
CREATE OR REPLACE FUNCTION public.iam_change_staff_role(p_actor uuid, p_target uuid, p_version integer, p_role text, p_grant boolean, p_reason text)
 RETURNS integer
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE rid uuid; v integer; affected integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.staff_may_manage(p_actor,p_target) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_role IS NULL OR NOT (p_role IN ('reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR p_grant IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid role command' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users WHERE id=p_target AND account_type='staff' AND status='active' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'owner target forbidden' USING ERRCODE='42501'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 IF NOT public.staff_may_assign(p_actor,rid) THEN RAISE EXCEPTION 'role outside your access' USING ERRCODE='42501'; END IF;
 IF p_grant THEN
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(p_target,rid,p_actor) ON CONFLICT DO NOTHING;
 ELSE
 -- Prevent leaving an active staff account without an active role.
 IF NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND ur.role_id<>rid) THEN RAISE EXCEPTION 'last role cannot be revoked' USING ERRCODE='42501'; END IF;
 UPDATE public.user_roles SET revoked_at=now(),revoked_by=p_actor WHERE user_id=p_target AND role_id=rid AND revoked_at IS NULL;
 END IF;
 GET DIAGNOSTICS affected=ROW_COUNT;
 IF affected<>1 THEN RAISE EXCEPTION 'role already in requested state' USING ERRCODE='40001'; END IF;
 IF p_grant AND public.staff_mixes_manage(p_target) THEN RAISE EXCEPTION 'manage_staff_conflict' USING ERRCODE='23514'; END IF;
 UPDATE public.users SET version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO v;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',CASE WHEN p_grant THEN 'staff.role.grant' ELSE 'staff.role.revoke' END,'user',p_target,jsonb_build_object('role',p_role,'reason',btrim(p_reason),'version',v));
 RETURN v;
END $function$;
CREATE OR REPLACE FUNCTION public.iam_provision_staff(p_actor uuid, p_issuer text, p_subject text, p_email text, p_role text, p_reason text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE uid uuid; rid uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_issuer IS NULL OR p_issuer !~ '^https://securetoken[.]google[.]com/[a-z0-9-]+$' OR p_subject IS NULL OR length(p_subject) NOT BETWEEN 1 AND 128 OR p_email IS NULL OR length(btrim(p_email)) NOT BETWEEN 3 AND 254 OR position('@' IN p_email)=0 OR p_role IS NULL OR NOT (p_role IN ('owner','reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid staff provisioning' USING ERRCODE='22023'; END IF;
 SELECT id INTO STRICT rid FROM public.roles WHERE code=p_role AND is_active;
 IF NOT public.staff_may_assign(p_actor,rid) THEN RAISE EXCEPTION 'role outside your access' USING ERRCODE='42501'; END IF;
 INSERT INTO public.users(email,password_hash,account_type,status,oidc_issuer,oidc_subject) VALUES(lower(btrim(p_email)),'!external-oidc-disabled','staff','active',p_issuer,p_subject) RETURNING id INTO uid;
 INSERT INTO public.user_roles(user_id,role_id,assigned_by) VALUES(uid,rid,p_actor);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','staff.provision','user',uid,jsonb_build_object('role',p_role,'reason',btrim(p_reason)));
 RETURN uid;
END $function$;
CREATE OR REPLACE FUNCTION public.iam_provision_named_staff(p_actor uuid,p_issuer text,p_subject text,p_email text,p_role text,p_name text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE uid uuid; v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_name,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid staff name' USING ERRCODE='22023'; END IF;
 uid:=public.iam_provision_staff(p_actor,p_issuer,p_subject,p_email,p_role,p_reason);
 v:=public.iam_set_staff_display_name(p_actor,uid,1,p_name,p_reason);
 RETURN jsonb_build_object('id',uid,'version',v);
END $$;
CREATE OR REPLACE FUNCTION public.staff_create(p_actor uuid, p_issuer text, p_subject text, p_username text, p_name text, p_role text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE result jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 -- The operator command below also accepts owner. Admin never creates an owner.
 IF p_role IS NULL OR NOT (p_role IN ('reviewer','operations','finance') OR EXISTS(SELECT 1 FROM public.roles x WHERE x.code=p_role AND x.is_active AND NOT x.is_system)) OR p_username IS NULL OR length(p_username) NOT BETWEEN 3 AND 30
  OR p_username !~ '^[a-z][a-z0-9]*([._-][a-z0-9]+)*$' THEN RAISE EXCEPTION 'invalid staff creation' USING ERRCODE='22023'; END IF;
 result:=public.iam_provision_named_staff(p_actor,p_issuer,p_subject,p_username||'@staff.shehnat.invalid',p_role,p_name,p_reason);
 UPDATE public.users SET staff_username=p_username WHERE id=(result->>'id')::uuid;
 RETURN result;
END $function$;
CREATE OR REPLACE FUNCTION public.staff_password_target(p_actor uuid,p_target uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE target public.users%ROWTYPE; v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.staff_may_manage(p_actor,p_target) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid password reset' USING ERRCODE='22023'; END IF;
 SELECT * INTO target FROM public.users WHERE id=p_target AND account_type='staff' AND version=p_version FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale staff version' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=p_target AND ur.revoked_at IS NULL AND r.code='owner') THEN RAISE EXCEPTION 'owner target forbidden' USING ERRCODE='42501'; END IF;
 IF target.staff_username IS NULL THEN RAISE EXCEPTION 'no password login' USING ERRCODE='22023'; END IF;
 UPDATE public.users SET version=version+1,token_version=token_version+1,updated_at=now() WHERE id=p_target RETURNING version INTO v;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','staff.password_reset_requested','user',p_target,jsonb_build_object('reason',btrim(p_reason),'version',v));
 RETURN jsonb_build_object('id',p_target,'version',v,'subject',target.oidc_subject);
END $$;
CREATE OR REPLACE FUNCTION public.owner_staff_manage(p_actor uuid,p_target uuid,p_version integer,p_action text,p_value text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v integer; target_status text;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.staff_may_manage(p_actor,p_target) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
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
CREATE OR REPLACE FUNCTION public.owner_staff_directory(p_actor uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO result FROM (
 SELECT u.id,u.email,u.staff_username AS username,u.staff_display_name AS display_name,u.status,u.version,
 coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb) AS roles,
 (u.id<>p_actor AND public.staff_may_manage(p_actor,u.id) AND NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND r.code='owner')) AS can_manage
 FROM public.users u WHERE u.account_type='staff' AND (p_after IS NULL OR u.id>p_after)
 ORDER BY u.id LIMIT (p_limit+1)) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
CREATE OR REPLACE FUNCTION public.staff_role_list(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.system DESC,lower(q.name),q.id),'[]'::jsonb) INTO items FROM (
  SELECT r.id,r.code,r.name,r.is_system AS system,r.is_active AS active,r.version,
   coalesce((SELECT jsonb_agg(pm.code ORDER BY pm.code) FROM public.role_permissions rp JOIN public.permissions pm ON pm.id=rp.permission_id WHERE rp.role_id=r.id),'[]'::jsonb) AS permissions,
   (SELECT count(*) FROM public.user_roles ur WHERE ur.role_id=r.id AND ur.revoked_at IS NULL) AS holders,
   public.staff_may_edit_role(p_actor,r.id) AS "canEdit",
   (r.is_active AND (NOT r.is_system OR r.code IN ('reviewer','operations','finance')) AND public.staff_may_assign(p_actor,r.id)) AS "canAssign"
  FROM public.roles r WHERE r.code<>'customer') q;
 RETURN jsonb_build_object('items',items);
END $$;
CREATE OR REPLACE FUNCTION public.staff_role_save(p_actor uuid,p_id uuid,p_version integer,p_name text,p_permissions text[],p_active boolean,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE target public.roles%ROWTYPE; label text:=btrim(coalesce(p_name,'')); ticks text[]; old_ticks text[]; decidable uuid[]:='{}';
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) AND NOT public.staff_is_manager(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 SELECT array_agg(DISTINCT t ORDER BY t) INTO ticks FROM unnest(p_permissions) t;
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR length(label) NOT BETWEEN 1 AND 100 OR p_active IS NULL
  OR ticks IS NULL OR cardinality(ticks)<>cardinality(p_permissions)
  OR NOT ticks <@ ARRAY['application.review','application.approve','listing.review','listing.approve','bank.verify','treasury.manage','shipment.operate','staff.manage']
  -- Manage staff goes only with the reviewing ticks.
  OR ('staff.manage'=ANY(ticks) AND NOT ticks <@ ARRAY['application.review','listing.review','staff.manage'])
  -- Approving needs the matching review tick, and the listing queue needs application review.
  OR ('application.approve'=ANY(ticks) AND NOT 'application.review'=ANY(ticks))
  OR ('listing.approve'=ANY(ticks) AND NOT 'listing.review'=ANY(ticks))
  OR ('listing.review'=ANY(ticks) AND NOT 'application.review'=ANY(ticks))
 THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023'; END IF;
 -- A staff manager ticks only what they hold.
 IF NOT public.common_is_owner(p_actor) AND NOT ticks <@ public.staff_ticks(p_actor) THEN RAISE EXCEPTION 'ticks outside your access' USING ERRCODE='42501'; END IF;
 IF p_id IS NOT NULL THEN
  SELECT * INTO target FROM public.roles WHERE id=p_id FOR UPDATE;
  IF NOT FOUND OR target.is_system OR NOT public.staff_may_edit_role(p_actor,p_id) THEN RAISE EXCEPTION 'role cannot be edited' USING ERRCODE='42501'; END IF;
  IF p_version IS DISTINCT FROM target.version THEN RAISE EXCEPTION 'stale role version' USING ERRCODE='40001'; END IF;
 ELSIF NOT p_active THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023';
 END IF;
 IF EXISTS(SELECT 1 FROM public.roles x WHERE lower(x.name)=lower(label) AND x.id IS DISTINCT FROM p_id) THEN RAISE EXCEPTION 'role_name_taken' USING ERRCODE='23505'; END IF;
 IF p_id IS NULL THEN
  INSERT INTO public.roles(code,name) VALUES('custom_'||replace(uuidv7()::text,'-',''),label) RETURNING * INTO target;
  old_ticks:='{}';
 ELSE
  SELECT coalesce(array_agg(pm.code::text ORDER BY pm.code),'{}') INTO old_ticks FROM public.role_permissions rp JOIN public.permissions pm ON pm.id=rp.permission_id WHERE rp.role_id=p_id;
  IF NOT p_active AND EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL) THEN RAISE EXCEPTION 'role_in_use' USING ERRCODE='23514'; END IF;
  -- Do not strand pending reviews. Assignment commands also lock the assignee.
  PERFORM 1 FROM public.users u WHERE u.id IN (SELECT ur.user_id FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL) ORDER BY u.id FOR UPDATE;
  SELECT coalesce(array_agg(q.id),'{}') INTO decidable FROM public.approval_requests q
   WHERE q.status='pending' AND q.assigned_to IN (SELECT ur.user_id FROM public.user_roles ur WHERE ur.role_id=p_id AND ur.revoked_at IS NULL)
   AND CASE WHEN q.subject_type='treasury_funding' THEN public.treasury_staff(q.assigned_to) AND public.common_can_review(q.assigned_to,q.current_step_id)
    ELSE public.iam_reviewer_eligible(q.assigned_to,q.id) END;
  UPDATE public.roles SET name=label,is_active=p_active,version=version+1 WHERE id=p_id RETURNING * INTO target;
 END IF;
 DELETE FROM public.role_permissions rp USING public.permissions pm WHERE rp.role_id=target.id AND pm.id=rp.permission_id AND NOT pm.code=ANY(ticks);
 INSERT INTO public.role_permissions(role_id,permission_id,assigned_by) SELECT target.id,pm.id,p_actor FROM public.permissions pm WHERE pm.code=ANY(ticks) ON CONFLICT(role_id,permission_id) DO NOTHING;
 IF (SELECT count(*) FROM public.role_permissions rp WHERE rp.role_id=target.id)<>cardinality(ticks) THEN RAISE EXCEPTION 'invalid role' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM public.user_roles ur WHERE ur.role_id=target.id AND ur.revoked_at IS NULL AND public.staff_mixes_manage(ur.user_id)) THEN RAISE EXCEPTION 'manage_staff_conflict' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.approval_requests q WHERE q.id=ANY(decidable)
   AND NOT CASE WHEN q.subject_type='treasury_funding' THEN public.treasury_staff(q.assigned_to) AND public.common_can_review(q.assigned_to,q.current_step_id)
    ELSE public.iam_reviewer_eligible(q.assigned_to,q.id) END) THEN RAISE EXCEPTION 'pending_assignments' USING ERRCODE='23514'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',CASE WHEN p_id IS NULL THEN 'staff.role.create' ELSE 'staff.role.update' END,'role',target.id,
  jsonb_build_object('reason',btrim(p_reason),'version',target.version,
   'before',CASE WHEN p_id IS NULL THEN NULL ELSE jsonb_build_object('permissions',old_ticks) END,
   'after',jsonb_build_object('name',label,'permissions',ticks,'active',p_active)));
 RETURN jsonb_build_object('id',target.id,'version',target.version);
END $$;
COMMIT;
