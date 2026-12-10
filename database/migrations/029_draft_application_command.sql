BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION iam_create_draft_application(p_actor uuid,p_type text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; a public.applications%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit') FOR SHARE OF p,u;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal') THEN RAISE EXCEPTION 'invalid application type' USING ERRCODE='22023'; END IF;
 INSERT INTO public.applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),pid,p_type,'draft') ON CONFLICT DO NOTHING RETURNING * INTO a;
 IF NOT FOUND THEN RAISE EXCEPTION 'open_application_exists' USING ERRCODE='23505'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','application.create','application',a.id);
 RETURN jsonb_build_object('id',a.id,'status',a.status,'version',a.version);
END $$;
REVOKE ALL ON FUNCTION iam_create_draft_application(uuid,text) FROM PUBLIC;
COMMIT;
