BEGIN;
-- ADW-054: staff may sign in with a short username and a password. Firebase keeps the
-- password; the username maps to a hidden address that can never receive mail.
ALTER TABLE public.users ADD COLUMN staff_username varchar(30) UNIQUE;
ALTER TABLE public.users ADD CONSTRAINT staff_username_scope CHECK (staff_username IS NULL OR
 (account_type='staff' AND length(staff_username)>=3 AND staff_username ~ '^[a-z][a-z0-9]*([._-][a-z0-9]+)*$' AND email=staff_username||'@staff.shehnat.invalid'));

-- The API creates the Firebase login with this issuer and subject in the same transaction.
CREATE FUNCTION public.staff_create(p_actor uuid,p_issuer text,p_subject text,p_username text,p_name text,p_role text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 -- The operator command below also accepts owner. Admin never creates an owner.
 IF p_role IS NULL OR p_role NOT IN ('reviewer','operations','finance') OR p_username IS NULL OR length(p_username) NOT BETWEEN 3 AND 30
  OR p_username !~ '^[a-z][a-z0-9]*([._-][a-z0-9]+)*$' THEN RAISE EXCEPTION 'invalid staff creation' USING ERRCODE='22023'; END IF;
 result:=public.iam_provision_named_staff(p_actor,p_issuer,p_subject,p_username||'@staff.shehnat.invalid',p_role,p_name,p_reason);
 UPDATE public.users SET staff_username=p_username WHERE id=(result->>'id')::uuid;
 RETURN result;
END $$;

-- Checks and audits the reset, then returns the Firebase ID. The password never reaches the database.
CREATE FUNCTION public.staff_password_target(p_actor uuid,p_target uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE target public.users%ROWTYPE; v integer;
BEGIN
 PERFORM pg_advisory_xact_lock(41902);
 IF NOT public.common_is_owner(p_actor) OR p_actor=p_target THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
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
REVOKE ALL ON FUNCTION public.staff_create(uuid,text,text,text,text,text,text),public.staff_password_target(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_create(uuid,text,text,text,text,text,text),public.staff_password_target(uuid,uuid,integer,text) TO shehnat_api_staff_review;

-- The three reads below add the username and change nothing else (from 074, 074 and 047).
CREATE OR REPLACE FUNCTION public.staff_self_identity(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 SELECT jsonb_build_object('id',u.id,'email',u.email,'username',u.staff_username,'displayName',u.staff_display_name,
 'roles',coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb))
 INTO result FROM public.users u WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'staff required' USING ERRCODE='42501'; END IF;
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION public.owner_staff_directory(p_actor uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO result FROM (
 SELECT u.id,u.email,u.staff_username AS username,u.staff_display_name AS display_name,u.status,u.version,
 coalesce((SELECT jsonb_agg(r.code ORDER BY r.code) FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE ur.user_id=u.id AND ur.revoked_at IS NULL),'[]'::jsonb) AS roles
 FROM public.users u WHERE u.account_type='staff' AND (p_after IS NULL OR u.id>p_after)
 ORDER BY u.id LIMIT (p_limit+1)) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
CREATE OR REPLACE FUNCTION public.staff_eligible_reviewers(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT public.iam_assignment_allowed(p_actor,p_request) THEN RAISE EXCEPTION 'assignment forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.email,q.id),'[]'::jsonb) INTO result FROM
 (SELECT u.id,u.email,u.staff_username AS username FROM public.users u WHERE public.iam_reviewer_eligible(u.id,p_request) ORDER BY u.email,u.id LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(result)>100 THEN result-100 ELSE result END,'hasMore',jsonb_array_length(result)>100);
END $$;
COMMIT;
