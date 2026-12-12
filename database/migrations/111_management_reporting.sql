BEGIN;
-- Proposed identity 075; coordinate before integration. Aggregate only, no PII or ledger records.
CREATE FUNCTION public.management_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='owner') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object(
 'listingStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.listings GROUP BY status) q),'{}'::jsonb),
 'applicationStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.applications GROUP BY status) q),'{}'::jsonb),
 'liveShipmentSteps',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT st.status,count(*) n FROM public.shipment_steps st JOIN public.shipments s ON s.id=st.shipment_id JOIN public.listings l ON l.approved_version_id=s.listing_version_id AND l.status='live' GROUP BY st.status) q),'{}'::jsonb),
 'asOf',statement_timestamp()
 ) INTO result;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.management_overview(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.management_overview(uuid) TO shehnat_api_trade;
COMMIT;
