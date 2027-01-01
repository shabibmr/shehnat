BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- Owner lists across all Deal Brokers: opportunities, active deals and current
-- shipments. Read only; money totals and lateness come from the same functions
-- that funding and the overdue queue use.

-- Whether the staff listing detail would open for this actor: the predicate of
-- trade_lock_listing_detail (063), without its lock and audit record.
CREATE FUNCTION public.staff_listing_openable(p_actor uuid,p_listing uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review')
 AND EXISTS(SELECT 1 FROM public.listings x JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id JOIN public.approval_workflow_steps s ON s.id=ar.current_step_id
  WHERE x.id=p_listing AND ((x.status='in_review' AND ar.status='pending') OR (x.status IN ('approved','live','cancelled') AND ar.status='approved' AND x.approved_version_id=v.id))
  AND public.common_can_review(p_actor,ar.current_step_id) AND (ar.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND s.allow_owner_override)))
$$;
REVOKE ALL ON FUNCTION public.staff_listing_openable(uuid,uuid) FROM PUBLIC;

-- Owner check and the filters every list shares.
CREATE FUNCTION public.broker_list_guard(p_actor uuid,p_limit integer,p_broker text)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF p_broker IS NOT NULL AND length(btrim(p_broker)) NOT BETWEEN 2 AND 100 THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.broker_list_guard(uuid,integer,text) FROM PUBLIC;

CREATE FUNCTION public.broker_name_matches(p_party uuid,p_term text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT p_term IS NULL OR EXISTS(SELECT 1 FROM public.parties p LEFT JOIN public.manager_profiles m ON m.party_id=p.id WHERE p.id=p_party
  AND (strpos(lower(coalesce(m.trading_name,'')),lower(btrim(p_term)))>0 OR strpos(lower(p.display_name),lower(btrim(p_term)))>0 OR starts_with(lower(p.party_number),lower(btrim(p_term)))))
$$;
REVOKE ALL ON FUNCTION public.broker_name_matches(uuid,text) FROM PUBLIC;

-- Cursor page from up to p_limit+1 rows already ordered by id, newest first.
CREATE FUNCTION public.broker_list_page(p_rows jsonb,p_limit integer)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('items',x.items,'hasMore',jsonb_array_length(p_rows)>p_limit,
  'nextCursor',CASE WHEN jsonb_array_length(p_rows)>p_limit THEN x.items->(p_limit-1)->>'id' END)
 FROM (SELECT CASE WHEN jsonb_array_length(p_rows)>p_limit THEN p_rows-p_limit ELSE p_rows END items) x
$$;
REVOKE ALL ON FUNCTION public.broker_list_page(jsonb,integer) FROM PUBLIC;

CREATE FUNCTION public.owner_broker_opportunities(p_actor uuid,p_before uuid,p_limit integer,p_broker_id uuid,p_broker text,p_status text,p_category uuid,p_origin uuid,p_destination uuid,p_q text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; term text:=lower(btrim(p_q));
BEGIN
 PERFORM public.broker_list_guard(p_actor,p_limit,p_broker);
 IF (p_status IS NOT NULL AND p_status NOT IN ('in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'))
  OR (p_q IS NOT NULL AND length(term) NOT BETWEEN 2 AND 100) THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT l.id,l.listing_number "listingNumber",v.name,l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",
   v.category_id "categoryId",v.origin_country_id "originCountryId",v.destination_country_id "destinationCountryId",l.status,
   v.funding_target_cents::text "fundingTargetCents",v.expected_sale_cents::text "expectedSaleCents",v.cycle_days "cycleDays",
   (SELECT max(r.requested_at) FROM public.listing_versions a JOIN public.approval_subjects s ON s.listing_version_id=a.id JOIN public.approval_requests r ON r.subject_id=s.id WHERE a.listing_id=l.id) "submittedAt",
   public.staff_listing_openable(p_actor,l.id) "canOpen"
  FROM public.listings l
  -- The approved terms once there are any, otherwise the latest revision.
  JOIN public.listing_versions v ON v.listing_id=l.id AND (v.id=l.approved_version_id OR (l.approved_version_id IS NULL AND v.revision=l.current_revision))
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  WHERE (p_before IS NULL OR l.id<p_before) AND l.status<>'draft'
   AND (p_broker_id IS NULL OR l.manager_party_id=p_broker_id) AND public.broker_name_matches(p.id,p_broker)
   AND (p_status IS NULL OR l.status=p_status) AND (p_category IS NULL OR v.category_id=p_category)
   AND (p_origin IS NULL OR v.origin_country_id=p_origin) AND (p_destination IS NULL OR v.destination_country_id=p_destination)
   AND (term IS NULL OR strpos(lower(v.name),term)>0 OR starts_with(lower(l.listing_number),term))
  ORDER BY l.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.broker_list_page(result,p_limit);
END $$;

-- Approved (funding open) and live listings. Funded excludes overrun top-ups and
-- refunds, as the full-funding rule does, so the three sources add up to it.
CREATE FUNCTION public.owner_broker_active_deals(p_actor uuid,p_before uuid,p_limit integer,p_broker_id uuid,p_broker text,p_funding text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.broker_list_guard(p_actor,p_limit,p_broker);
 IF p_funding IS NOT NULL AND p_funding NOT IN ('full','partial') THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT l.id,l.listing_number "listingNumber",v.name,l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",l.status,
   v.funding_target_cents::text "targetCents",f.funded::text "fundedCents",greatest(v.funding_target_cents-f.funded,0)::text "remainingCents",
   floor(f.funded*100/v.funding_target_cents)::integer "fundedPercent",
   f.broker::text "brokerCents",f.investor::text "investorCents",f.treasury::text "treasuryCents",
   l.live_at "liveAt",public.staff_listing_openable(p_actor,l.id) "canOpen"
  FROM public.listings l
  JOIN public.listing_versions v ON v.id=l.approved_version_id
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  CROSS JOIN LATERAL (
   SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0) funded,
    coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='manager'),0) broker,
    coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='investor'),0) investor,
    coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='treasury'),0) treasury
   FROM public.contributions c
   LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id
   LEFT JOIN public.funding_requests fr ON fr.id=c.funding_request_id
   WHERE c.listing_id=l.id AND fr.request_type IS DISTINCT FROM 'overrun_fill'
  ) f
  WHERE (p_before IS NULL OR l.id<p_before) AND l.status IN ('approved','live')
   AND (p_broker_id IS NULL OR l.manager_party_id=p_broker_id) AND public.broker_name_matches(p.id,p_broker)
   AND (p_funding IS NULL OR (p_funding='full')=(f.funded>=v.funding_target_cents))
  ORDER BY l.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.broker_list_page(result,p_limit);
END $$;

-- Every shipment of an approved or live listing; it stays until the listing closes.
CREATE FUNCTION public.owner_broker_shipments(p_actor uuid,p_before uuid,p_limit integer,p_broker_id uuid,p_broker text,p_stage integer,p_late_only boolean)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.broker_list_guard(p_actor,p_limit,p_broker);
 IF p_stage IS NOT NULL AND p_stage NOT BETWEEN 0 AND 6 THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT s.id,s.shipment_number "shipmentNumber",s.name "shipmentName",l.id "listingId",l.listing_number "listingNumber",v.name "listingName",
   l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",
   v.origin_country_id "originCountryId",v.destination_country_id "destinationCountryId",
   g.derived_stage "stageNo",(SELECT name FROM public.shipment_stages WHERE stage_no=g.derived_stage) "stageName",
   step.name "currentStep",step.planned "plannedAt",sch.late,
   (SELECT count(*) FROM public.shipment_steps x WHERE x.shipment_id=s.id AND x.status='done' AND x.verification_required)::integer "awaitingVerification",
   (SELECT count(*) FROM public.shipment_expenses x WHERE x.shipment_id=s.id AND x.status='proposed')::integer "expensesAwaiting",
   (SELECT count(*) FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes c ON c.id=a.change_id WHERE c.shipment_id=s.id AND a.status IN ('proposed','reviewed'))::integer "changesAwaiting",
   public.staff_listing_openable(p_actor,l.id) "canOpen"
  FROM public.listings l
  JOIN public.listing_versions v ON v.id=l.approved_version_id
  JOIN public.shipments s ON s.listing_version_id=v.id
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  JOIN public.shipment_progress g ON g.shipment_id=s.id
  -- Late as the overdue queue defines it: a live listing past its own schedule or a late step.
  CROSS JOIN LATERAL (
   SELECT l.status='live' AND (coalesce((public.shipment_schedule(v.id)->>'late')::boolean,false)
    OR EXISTS(SELECT 1 FROM jsonb_array_elements(public.shipment_step_schedule(s.id)) e WHERE (e->>'late')::boolean)) late
  ) sch
  LEFT JOIN LATERAL (
   SELECT e.name,(SELECT t->>'expectedEndAt' FROM jsonb_array_elements(public.shipment_step_schedule(s.id)) t WHERE t->>'stepId'=e.id::text) planned
   FROM public.shipment_effective_steps e
   WHERE e.shipment_id=s.id AND NOT (e.status IN ('verified','skipped') OR (e.status='done' AND NOT e.verification_required))
   ORDER BY e.effective_sequence_no LIMIT 1
  ) step ON true
  WHERE (p_before IS NULL OR s.id<p_before) AND l.status IN ('approved','live')
   AND (p_broker_id IS NULL OR l.manager_party_id=p_broker_id) AND public.broker_name_matches(p.id,p_broker)
   AND (p_stage IS NULL OR g.derived_stage=p_stage) AND (p_late_only IS NOT TRUE OR sch.late)
  ORDER BY s.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.broker_list_page(result,p_limit);
END $$;

REVOKE ALL ON FUNCTION public.owner_broker_opportunities(uuid,uuid,integer,uuid,text,text,uuid,uuid,uuid,text),
 public.owner_broker_active_deals(uuid,uuid,integer,uuid,text,text),
 public.owner_broker_shipments(uuid,uuid,integer,uuid,text,integer,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_broker_opportunities(uuid,uuid,integer,uuid,text,text,uuid,uuid,uuid,text),
 public.owner_broker_active_deals(uuid,uuid,integer,uuid,text,text),
 public.owner_broker_shipments(uuid,uuid,integer,uuid,text,integer,boolean) TO shehnat_api_staff_review;
COMMIT;
