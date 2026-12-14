BEGIN;
-- Additive permission enforcement; retain original owner and ACL via replacement.
CREATE OR REPLACE FUNCTION public.kyc_read_own_application(p_actor uuid,p_application uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE; r public.approval_requests%ROWTYPE;
BEGIN
 SELECT ap.* INTO a FROM public.applications ap JOIN public.parties p ON p.id=ap.party_id JOIN public.users u ON u.id=p.user_id WHERE ap.id=p_application AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND ap.application_type='identity_kyc';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles permission_role ON permission_role.id=ur.role_id AND permission_role.is_active
 JOIN public.role_permissions rp ON rp.role_id=permission_role.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='application.submit') THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 SELECT ar.* INTO r FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision;
 RETURN jsonb_build_object('id',a.id,'status',a.status,'version',a.version,'revision',a.current_revision,'decisionReason',a.decision_reason,'submittedAt',a.submitted_at,'approvalStatus',r.status);
END $$;
COMMIT;
