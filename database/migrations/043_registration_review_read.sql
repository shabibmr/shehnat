BEGIN;
CREATE FUNCTION public.staff_rejected_registrations(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 RETURN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) FROM
 (SELECT a.id,a.application_type,a.status,a.version,a.current_revision,p.display_name,a.decision_reason
 FROM public.applications a JOIN public.parties p ON p.id=a.party_id
 WHERE a.status='rejected' AND a.application_type IN ('identity_kyc','manager_registration')
 ORDER BY a.updated_at DESC,a.id LIMIT 100) q);
END $$;
REVOKE ALL ON FUNCTION public.staff_rejected_registrations(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_rejected_registrations(uuid) TO shehnat_api_staff_review;
-- Do not grant direct access to decision reasons across applicants.
CREATE FUNCTION public.own_registration_states(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND account_type='customer' AND status='active') THEN RAISE EXCEPTION 'customer_required' USING ERRCODE='42501'; END IF;
 RETURN (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id),'[]'::jsonb) FROM
 (SELECT a.id,a.application_type,a.status,a.current_revision,a.version,a.created_at,
 CASE WHEN a.status IN ('returned','rejected') THEN a.decision_reason ELSE NULL END AS decision_reason
 FROM public.applications a JOIN public.parties p ON p.id=a.party_id
 WHERE p.user_id=p_actor ORDER BY a.created_at DESC,a.id LIMIT 100) q);
END $$;
REVOKE ALL ON FUNCTION public.own_registration_states(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.own_registration_states(uuid) TO shehnat_api_onboarding;
CREATE FUNCTION public.staff_is_registration_owner(p_actor uuid) RETURNS boolean LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $owner$ SELECT public.common_is_owner(p_actor) $owner$;
REVOKE ALL ON FUNCTION public.staff_is_registration_owner(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_is_registration_owner(uuid) TO shehnat_api_staff_review;
COMMIT;
