BEGIN;
-- Provisional 088: bounded date-window activity reports. No current-state history reconstruction.
CREATE FUNCTION public.staff_operations_activity(p_actor uuid,p_from date,p_until date,p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 THEN RAISE EXCEPTION 'invalid report window' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('executionActions',coalesce((SELECT jsonb_object_agg(action,n::text) FROM (SELECT h.action,count(*) n FROM public.shipment_execution_history h JOIN public.shipments s ON s.id=h.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND h.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND h.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY h.action) q),'{}'::jsonb),
 'expenseCurrentStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT e.status,count(*) n FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND e.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND e.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY e.status) q),'{}'::jsonb),
 'dateBasis','created_at_utc','amendmentAware',false,'asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.staff_compliance_activity(p_actor uuid,p_from date,p_until date,p_type text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='owner') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 OR (p_type IS NOT NULL AND p_type NOT IN ('identity_kyc','kyc_renewal','investor_registration','manager_registration')) THEN RAISE EXCEPTION 'invalid report filters' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('applicationCurrentStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT a.status,count(*) n FROM public.applications a WHERE a.application_type IN ('identity_kyc','kyc_renewal','investor_registration','manager_registration') AND (p_type IS NULL OR a.application_type=p_type) AND a.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND a.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY a.status) q),'{}'::jsonb),
 'submissionCount',(SELECT count(*)::text FROM public.application_versions v JOIN public.applications a ON a.id=v.application_id WHERE a.application_type IN ('identity_kyc','kyc_renewal','investor_registration','manager_registration') AND (p_type IS NULL OR a.application_type=p_type) AND v.submitted_at>=p_from::timestamp AT TIME ZONE 'UTC' AND v.submitted_at<p_until::timestamp AT TIME ZONE 'UTC'),
 'dateBasis','created_or_submitted_at_utc','asOf',statement_timestamp());
END $$;
-- One statement snapshot for complete bounded CSV; refuse oversized results rather than truncate.
CREATE FUNCTION public.staff_treasury_export(p_actor uuid,p_from date,p_until date,p_status text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 OR (p_status IS NOT NULL AND p_status NOT IN ('proposed','approved','rejected','executed','cancelled')) THEN RAISE EXCEPTION 'invalid report filters' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'listingId',q.listing_id,'requestType',q.request_type,'status',q.status,'amountCents',q.amount_cents::text,'createdAt',q.created_at) ORDER BY q.id),'[]'::jsonb) INTO items
 FROM (SELECT f.id,f.listing_id,f.request_type,f.status,f.amount_cents,f.created_at FROM public.funding_requests f WHERE f.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND f.created_at<p_until::timestamp AT TIME ZONE 'UTC' AND (p_status IS NULL OR f.status=p_status) ORDER BY f.id LIMIT 1001) q;
 IF jsonb_array_length(items)>1000 THEN RAISE EXCEPTION 'export exceeds bounded capacity' USING ERRCODE='54000'; END IF;
 RETURN jsonb_build_object('items',items,'asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_operations_activity(uuid,date,date,uuid),public.staff_compliance_activity(uuid,date,date,text),public.staff_treasury_export(uuid,date,date,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_operations_activity(uuid,date,date,uuid),public.staff_compliance_activity(uuid,date,date,text),public.staff_treasury_export(uuid,date,date,text) TO shehnat_api_trade;
COMMIT;
