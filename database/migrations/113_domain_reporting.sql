BEGIN;
-- Proposed 077. Existing operations capability and owner/reviewer permissions only.
CREATE FUNCTION public.staff_operations_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('liveListings',(SELECT count(*)::text FROM public.listings WHERE status='live'),
 'shipmentStages',coalesce((SELECT jsonb_object_agg(stage,n::text) FROM (SELECT p.derived_stage::text stage,count(*) n FROM public.shipment_progress p JOIN public.listings l ON l.approved_version_id=p.listing_version_id WHERE l.status='live' GROUP BY p.derived_stage) q),'{}'::jsonb),
 'expenseStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT e.status,count(*) n FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listings l ON l.approved_version_id=s.listing_version_id WHERE l.status='live' GROUP BY e.status) q),'{}'::jsonb),
 'amendmentAware',false,'asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.staff_compliance_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='owner') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('kycStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT kyc_status status,count(*) n FROM public.parties GROUP BY kyc_status) q),'{}'::jsonb),
 'registrationStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.applications WHERE application_type IN ('identity_kyc','kyc_renewal','investor_registration','manager_registration') GROUP BY status) q),'{}'::jsonb),
 'activeRestrictions',(SELECT count(*)::text FROM public.party_restrictions WHERE released_at IS NULL AND effective_from<=statement_timestamp() AND (effective_to IS NULL OR effective_to>statement_timestamp())),
 'asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_operations_overview(uuid),public.staff_compliance_overview(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_operations_overview(uuid),public.staff_compliance_overview(uuid) TO shehnat_api_trade;
COMMIT;
