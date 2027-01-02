BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- The owner's Broker Hub: one read of every tile at one time. Each number is defined
-- as the list that its tile opens defines it, so it can be checked against rows.
-- A tile that cannot be computed is null, never zero, and does not fail the others.
CREATE FUNCTION public.owner_deal_broker_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE brokers jsonb; registrations bigint; reviews bigint; listing_counts jsonb; deals jsonb; exposure jsonb; contributions text; late bigint;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;

 -- The Deal Broker list, counted by role status.
 BEGIN
  SELECT jsonb_build_object('active',count(*) FILTER(WHERE r.status='active'),'suspended',count(*) FILTER(WHERE r.status='suspended'),
    'revoked',count(*) FILTER(WHERE r.status='revoked')) INTO brokers
  FROM public.manager_profiles m JOIN public.party_roles r ON r.party_id=m.party_id AND r.role_code='manager';
 EXCEPTION WHEN OTHERS THEN brokers:=NULL; RAISE WARNING 'broker hub: brokers unavailable (%)',SQLSTATE; END;

 -- Every pending request, whoever it is assigned to.
 BEGIN
  SELECT count(*) INTO registrations FROM public.approval_requests WHERE status='pending' AND subject_type='manager_registration';
 EXCEPTION WHEN OTHERS THEN registrations:=NULL; RAISE WARNING 'broker hub: registrations unavailable (%)',SQLSTATE; END;
 BEGIN
  SELECT count(*) INTO reviews FROM public.approval_requests WHERE status='pending' AND subject_type='listing_review';
 EXCEPTION WHEN OTHERS THEN reviews:=NULL; RAISE WARNING 'broker hub: listing reviews unavailable (%)',SQLSTATE; END;

 BEGIN
  SELECT coalesce(jsonb_object_agg(q.status,q.n),'{}'::jsonb) INTO listing_counts
  -- A listing withdrawn before it had any terms is in neither.
  FROM (SELECT l.status,count(*) n FROM public.listings l
   JOIN public.listing_versions v ON v.listing_id=l.id AND (v.id=l.approved_version_id OR (l.approved_version_id IS NULL AND v.revision=l.current_revision))
   WHERE l.status<>'draft' GROUP BY l.status) q;
 EXCEPTION WHEN OTHERS THEN listing_counts:=NULL; RAISE WARNING 'broker hub: listings unavailable (%)',SQLSTATE; END;

 -- Funding progress: approved and live listings.
 BEGIN
  SELECT jsonb_build_object('count',count(*),'targetCents',coalesce(sum(v.funding_target_cents),0)::text,'fundedCents',coalesce(sum(f.funded),0)::text) INTO deals
  FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id
  CROSS JOIN LATERAL public.deal_funding(l.id) f
  WHERE l.status IN ('approved','live');
 EXCEPTION WHEN OTHERS THEN deals:=NULL; RAISE WARNING 'broker hub: active deals unavailable (%)',SQLSTATE; END;

 BEGIN
  SELECT jsonb_build_object('limitCents',coalesce(sum(m.exposure_limit),0)::text,
    'usedCents',coalesce(sum(public.deal_broker_exposure_used(m.party_id)),0)::text) INTO exposure
  FROM public.manager_profiles m JOIN public.party_roles r ON r.party_id=m.party_id AND r.role_code='manager' AND r.status='active';
 EXCEPTION WHEN OTHERS THEN exposure:=NULL; RAISE WARNING 'broker hub: exposure unavailable (%)',SQLSTATE; END;

 BEGIN
  SELECT coalesce(sum(f.broker),0)::text INTO contributions
  FROM public.listings l CROSS JOIN LATERAL public.deal_funding(l.id) f WHERE l.status='live';
 EXCEPTION WHEN OTHERS THEN contributions:=NULL; RAISE WARNING 'broker hub: contributions unavailable (%)',SQLSTATE; END;

 -- The rows of the shipment list with "Late only".
 BEGIN
  SELECT count(*) INTO late
  FROM public.listings l
  JOIN public.listing_versions v ON v.id=l.approved_version_id
  JOIN public.shipments s ON s.listing_version_id=v.id
  JOIN public.shipment_progress g ON g.shipment_id=s.id
  LEFT JOIN public.shipment_execution_runs run ON run.shipment_id=s.id
  WHERE l.status='live' AND (run.shipment_id IS NOT NULL OR public.initial_funded_capital(l.id)>=v.funding_target_cents)
   AND (coalesce((public.shipment_schedule(v.id)->>'late')::boolean,false)
    OR EXISTS(SELECT 1 FROM jsonb_array_elements(public.shipment_step_schedule(s.id)) e WHERE (e->>'late')::boolean));
 EXCEPTION WHEN OTHERS THEN late:=NULL; RAISE WARNING 'broker hub: late shipments unavailable (%)',SQLSTATE; END;

 RETURN jsonb_build_object('asOf',statement_timestamp(),'brokers',brokers,'pendingRegistrations',registrations,
  'pendingListingReviews',reviews,'listingsByStatus',listing_counts,'activeDeals',deals,'exposure',exposure,
  'brokerContributionsCents',contributions,'lateShipments',late);
END $$;

REVOKE ALL ON FUNCTION public.owner_deal_broker_overview(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_overview(uuid) TO shehnat_api_staff_review;
COMMIT;
