BEGIN;
-- Candidate 141: historical action counts and explicitly current effective-plan snapshot.
CREATE OR REPLACE FUNCTION public.staff_operations_activity(p_actor uuid,p_from date,p_until date,p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_from IS NULL OR p_until IS NULL OR NOT isfinite(p_from) OR NOT isfinite(p_until) OR p_until<=p_from OR p_until-p_from>366 THEN RAISE EXCEPTION 'invalid report window' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('executionActions',coalesce((SELECT jsonb_object_agg(action,n::text) FROM (SELECT h.action,count(*) n FROM public.shipment_execution_history h JOIN public.shipments s ON s.id=h.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND h.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND h.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY h.action) q),'{}'::jsonb),
 'expenseCurrentStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT e.status,count(*) n FROM public.shipment_expenses e JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND e.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND e.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY e.status) q),'{}'::jsonb),
 'amendmentActions',coalesce((SELECT jsonb_object_agg(action,n::text) FROM (
  SELECT e.action,count(*) n FROM public.shipment_change_events e JOIN public.shipment_plan_changes c ON c.id=e.amendment_id JOIN public.shipments s ON s.id=c.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id
  WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND e.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND e.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY e.action) q),'{}'::jsonb),
 'incidentActions',coalesce((SELECT jsonb_object_agg(action,n::text) FROM (
  SELECT e.action,count(*) n FROM public.shipment_change_events e JOIN public.shipment_incident_reports i ON i.id=e.incident_id JOIN public.shipments s ON s.id=i.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id
  WHERE (p_listing IS NULL OR v.listing_id=p_listing) AND e.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND e.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY e.action) q),'{}'::jsonb),
 'effectiveStepCurrentStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (
  SELECT st.status,count(*) n FROM public.shipment_effective_steps st JOIN public.shipments s ON s.id=st.shipment_id JOIN public.listings l ON l.approved_version_id=s.listing_version_id
  WHERE (p_listing IS NULL OR l.id=p_listing) AND s.created_at>=p_from::timestamp AT TIME ZONE 'UTC' AND s.created_at<p_until::timestamp AT TIME ZONE 'UTC' GROUP BY st.status) q),'{}'::jsonb),
 'dateBasis','created_at_utc','effectiveStepBasis','current_approved_shipments_created_in_window','amendmentAware',true,'asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_operations_activity(uuid,date,date,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_operations_activity(uuid,date,date,uuid) TO shehnat_api_trade;
COMMIT;
