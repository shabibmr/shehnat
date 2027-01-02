BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- Opportunities, active deals, shipments, one deal and its escrow statement, for the
-- owner, operations and finance (owner decision 2027-01-02). Reviewers keep only the
-- listings assigned to them. Read only; money totals and lateness come from the same
-- functions that funding and the overdue queue use.

CREATE FUNCTION public.deal_list_guard(p_actor uuid,p_limit integer,p_broker text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.deal_staff(p_actor) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 IF p_broker IS NOT NULL AND length(btrim(p_broker)) NOT BETWEEN 2 AND 100 THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.deal_list_guard(uuid,integer,text) FROM PUBLIC;

CREATE FUNCTION public.deal_broker_matches(p_party uuid,p_term text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT p_term IS NULL OR EXISTS(SELECT 1 FROM public.parties p LEFT JOIN public.manager_profiles m ON m.party_id=p.id WHERE p.id=p_party
  AND (strpos(lower(coalesce(m.trading_name,'')),lower(btrim(p_term)))>0 OR strpos(lower(p.display_name),lower(btrim(p_term)))>0 OR starts_with(lower(p.party_number),lower(btrim(p_term)))))
$$;
REVOKE ALL ON FUNCTION public.deal_broker_matches(uuid,text) FROM PUBLIC;

-- Cursor page from up to p_limit+1 rows already ordered by id, newest first.
CREATE FUNCTION public.deal_list_page(p_rows jsonb,p_limit integer) RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('items',x.items,'hasMore',jsonb_array_length(p_rows)>p_limit,
  'nextCursor',CASE WHEN jsonb_array_length(p_rows)>p_limit THEN x.items->(p_limit-1)->>'id' END)
 FROM (SELECT CASE WHEN jsonb_array_length(p_rows)>p_limit THEN p_rows-p_limit ELSE p_rows END items) x
$$;
REVOKE ALL ON FUNCTION public.deal_list_page(jsonb,integer) FROM PUBLIC;

-- Funded excludes overrun top-ups and refunds, as the full-funding rule does, so the
-- three sources add up to it.
CREATE FUNCTION public.deal_funding(p_listing uuid,OUT funded numeric,OUT broker numeric,OUT investor numeric,OUT treasury numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0),
  coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='manager'),0),
  coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='investor'),0),
  coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)) FILTER(WHERE c.source='treasury'),0)
 FROM public.contributions c
 LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id
 LEFT JOIN public.funding_requests fr ON fr.id=c.funding_request_id
 WHERE c.listing_id=p_listing AND fr.request_type IS DISTINCT FROM 'overrun_fill'
$$;
REVOKE ALL ON FUNCTION public.deal_funding(uuid) FROM PUBLIC;

CREATE FUNCTION public.staff_opportunities(p_actor uuid,p_before uuid,p_limit integer,p_broker text,p_status text,p_category uuid,p_origin uuid,p_destination uuid,p_q text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; term text:=lower(btrim(p_q));
BEGIN
 PERFORM public.deal_list_guard(p_actor,p_limit,p_broker);
 IF (p_status IS NOT NULL AND p_status NOT IN ('in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'))
  OR (p_q IS NOT NULL AND length(term) NOT BETWEEN 2 AND 100) THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT l.id,l.listing_number "listingNumber",v.name,l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",
   v.category_id "categoryId",v.origin_country_id "originCountryId",v.destination_country_id "destinationCountryId",l.status,
   v.funding_target_cents::text "fundingTargetCents",v.expected_sale_cents::text "expectedSaleCents",v.cycle_days "cycleDays",
   (SELECT max(r.requested_at) FROM public.listing_versions a JOIN public.approval_subjects s ON s.listing_version_id=a.id JOIN public.approval_requests r ON r.subject_id=s.id WHERE a.listing_id=l.id) "submittedAt"
  FROM public.listings l
  -- The approved terms once there are any, otherwise the latest revision.
  JOIN public.listing_versions v ON v.listing_id=l.id AND (v.id=l.approved_version_id OR (l.approved_version_id IS NULL AND v.revision=l.current_revision))
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  WHERE (p_before IS NULL OR l.id<p_before) AND l.status<>'draft' AND public.deal_broker_matches(p.id,p_broker)
   AND (p_status IS NULL OR l.status=p_status) AND (p_category IS NULL OR v.category_id=p_category)
   AND (p_origin IS NULL OR v.origin_country_id=p_origin) AND (p_destination IS NULL OR v.destination_country_id=p_destination)
   AND (term IS NULL OR strpos(lower(v.name),term)>0 OR starts_with(lower(l.listing_number),term))
  ORDER BY l.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.deal_list_page(result,p_limit);
END $$;

-- Approved (awaiting the Broker contribution) and live listings.
CREATE FUNCTION public.staff_active_deals(p_actor uuid,p_before uuid,p_limit integer,p_broker text,p_funding text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.deal_list_guard(p_actor,p_limit,p_broker);
 IF p_funding IS NOT NULL AND p_funding NOT IN ('full','partial') THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT l.id,l.listing_number "listingNumber",v.name,l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",l.status,
   v.funding_target_cents::text "targetCents",f.funded::text "fundedCents",greatest(v.funding_target_cents-f.funded,0)::text "remainingCents",
   floor(f.funded*100/v.funding_target_cents)::integer "fundedPercent",
   f.broker::text "brokerCents",f.investor::text "investorCents",f.treasury::text "treasuryCents",l.live_at "liveAt"
  FROM public.listings l
  JOIN public.listing_versions v ON v.id=l.approved_version_id
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  CROSS JOIN LATERAL public.deal_funding(l.id) f
  WHERE (p_before IS NULL OR l.id<p_before) AND l.status IN ('approved','live') AND public.deal_broker_matches(p.id,p_broker)
   AND (p_funding IS NULL OR (p_funding='full')=(f.funded>=v.funding_target_cents))
  ORDER BY l.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.deal_list_page(result,p_limit);
END $$;

-- An opportunity is a shipment once it is fully funded. 'opened' is false only for a deal
-- that filled while shipment execution was off; operations opens that one by hand.
CREATE FUNCTION public.staff_shipments(p_actor uuid,p_before uuid,p_limit integer,p_broker text,p_status text,p_stage integer,p_late_only boolean) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.deal_list_guard(p_actor,p_limit,p_broker);
 IF (p_stage IS NOT NULL AND p_stage NOT BETWEEN 0 AND 6) OR (p_status IS NOT NULL AND p_status NOT IN ('live','completed')) THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT s.id,s.shipment_number "shipmentNumber",s.name "shipmentName",l.id "listingId",l.listing_number "listingNumber",v.name "listingName",l.status,
   l.manager_party_id "brokerId",coalesce(m.trading_name,p.display_name) "brokerName",
   v.origin_country_id "originCountryId",v.destination_country_id "destinationCountryId",
   g.derived_stage "stageNo",(SELECT name FROM public.shipment_stages WHERE stage_no=g.derived_stage) "stageName",
   step.name "currentStep",step.planned "plannedAt",sch.late,run.shipment_id IS NOT NULL "opened",
   (SELECT count(*) FROM public.shipment_steps x WHERE x.shipment_id=s.id AND x.status='done' AND x.verification_required)::integer "awaitingVerification",
   (SELECT count(*) FROM public.shipment_expenses x WHERE x.shipment_id=s.id AND x.status='proposed')::integer "expensesAwaiting",
   (SELECT count(*) FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes c ON c.id=a.change_id WHERE c.shipment_id=s.id AND a.status IN ('proposed','reviewed'))::integer "changesAwaiting"
  FROM public.listings l
  JOIN public.listing_versions v ON v.id=l.approved_version_id
  JOIN public.shipments s ON s.listing_version_id=v.id
  JOIN public.parties p ON p.id=l.manager_party_id
  LEFT JOIN public.manager_profiles m ON m.party_id=p.id
  LEFT JOIN public.shipment_execution_runs run ON run.shipment_id=s.id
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
  WHERE (p_before IS NULL OR s.id<p_before) AND l.status=ANY(CASE WHEN p_status IS NULL THEN ARRAY['live','completed'] ELSE ARRAY[p_status] END)
   AND (run.shipment_id IS NOT NULL OR public.initial_funded_capital(l.id)>=v.funding_target_cents)
   AND public.deal_broker_matches(p.id,p_broker)
   AND (p_stage IS NULL OR g.derived_stage=p_stage) AND (p_late_only IS NOT TRUE OR sch.late)
  ORDER BY s.id DESC LIMIT (p_limit+1)
 ) q;
 RETURN public.deal_list_page(result,p_limit);
END $$;

-- One deal from posting to payout.
CREATE FUNCTION public.staff_deal(p_actor uuid,p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT public.deal_staff(p_actor) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('id',l.id,'listingNumber',l.listing_number,'name',v.name,'status',l.status,'brokerId',l.manager_party_id,'brokerName',coalesce(m.trading_name,p.display_name),
  'originCountryId',v.origin_country_id,'destinationCountryId',v.destination_country_id,'liveAt',l.live_at,
  'targetCents',v.funding_target_cents::text,'fundedCents',f.funded::text,'remainingCents',greatest(v.funding_target_cents-f.funded,0)::text,
  'brokerCents',f.broker::text,'investorCents',f.investor::text,'treasuryCents',f.treasury::text,
  'brokerDueCents',ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100)::text,
  'decisionReason',CASE WHEN l.status IN ('returned','rejected') THEN (SELECT a.reason FROM public.approval_actions a JOIN public.approval_requests r ON r.id=a.request_id JOIN public.approval_subjects s ON s.id=r.subject_id WHERE s.listing_version_id=v.id AND a.action IN ('return','reject') ORDER BY a.created_at DESC LIMIT 1) END,
  'shipments',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'opened',run.shipment_id IS NOT NULL,'openedAt',run.activated_at,'stageNo',g.derived_stage,'stageName',(SELECT name FROM public.shipment_stages WHERE stage_no=g.derived_stage)) ORDER BY s.shipment_number),'[]'::jsonb)
   FROM public.shipments s JOIN public.shipment_progress g ON g.shipment_id=s.id LEFT JOIN public.shipment_execution_runs run ON run.shipment_id=s.id WHERE s.listing_version_id=v.id AND v.id=l.approved_version_id),
  'escrow',(SELECT jsonb_build_object('code',a.code,'openedAt',a.created_at,'balanceCents',b.balance_cents::text,
    'inCents',(SELECT coalesce(sum(e.amount_cents),0)::text FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id AND t.status='posted' WHERE e.account_id=a.id AND e.amount_cents>0),
    'outCents',(SELECT coalesce(-sum(e.amount_cents),0)::text FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id AND t.status='posted' WHERE e.account_id=a.id AND e.amount_cents<0))
   FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow'))
 INTO result
 FROM public.listings l
 JOIN public.listing_versions v ON v.listing_id=l.id AND (v.id=l.approved_version_id OR (l.approved_version_id IS NULL AND v.revision=l.current_revision))
 JOIN public.parties p ON p.id=l.manager_party_id
 LEFT JOIN public.manager_profiles m ON m.party_id=p.id
 CROSS JOIN LATERAL public.deal_funding(l.id) f
 WHERE l.id=p_listing AND l.status<>'draft';
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN result;
END $$;

-- Every posted movement on the deal's escrow account, newest first, with the balance after it.
CREATE FUNCTION public.staff_escrow_statement(p_actor uuid,p_listing uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE escrow uuid; result jsonb;
BEGIN
 PERFORM public.deal_list_guard(p_actor,p_limit,NULL);
 IF NOT EXISTS(SELECT 1 FROM public.listings WHERE id=p_listing AND status<>'draft') THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT id INTO escrow FROM public.ledger_accounts WHERE listing_id=p_listing AND kind='escrow';
 WITH entries AS (
  SELECT e.id,t.id txn,t.kind,t.posted_at,e.amount_cents,sum(e.amount_cents) OVER(ORDER BY t.posted_at,e.id) balance
  FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id AND t.status='posted' WHERE e.account_id=escrow
 ), page AS (
  SELECT * FROM entries WHERE p_before IS NULL OR (posted_at,id)<(SELECT posted_at,id FROM entries WHERE id=p_before) ORDER BY posted_at DESC,id DESC LIMIT (p_limit+1)
 )
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',x.id,'journalId',x.txn,'kind',x.kind,'postedAt',x.posted_at,'amountCents',x.amount_cents::text,'balanceCents',x.balance::text,
  'otherSide',CASE WHEN o.sides=1 THEN o.name END,'otherSides',o.sides) ORDER BY x.posted_at DESC,x.id DESC),'[]'::jsonb) INTO result
 FROM page x CROSS JOIN LATERAL (
  SELECT count(*)::integer sides,min(coalesce(p.display_name,a.kind)) name FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id LEFT JOIN public.parties p ON p.id=a.party_id WHERE e.transaction_id=x.txn AND e.account_id<>escrow
 ) o;
 RETURN public.deal_list_page(result,p_limit);
END $$;

-- The same staff open the full listing and the shipment plan, to read.
DO $compose$
DECLARE src text:=pg_get_functiondef('public.trade_lock_listing_detail(uuid,uuid,boolean)'::regprocedure);
 open_anchor text:=' IF p_staff THEN'||chr(10)||' IF NOT EXISTS('; read_src text:=pg_get_functiondef('public.shipment_execution_read(uuid,uuid)'::regprocedure);
 read_anchor text:=' PERFORM public.shipment_actor(p_actor,l.manager_party_id);';
BEGIN
 IF array_length(string_to_array(src,open_anchor),1) IS DISTINCT FROM 2 OR array_length(string_to_array(read_src,read_anchor),1) IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'staff reads changed; reconcile this migration'; END IF;
 EXECUTE replace(src,open_anchor,' IF p_staff AND public.deal_staff(p_actor) THEN'||chr(10)||' SELECT x.* INTO l FROM public.listings x WHERE x.id=p_listing AND x.status<>''draft'' FOR SHARE OF x;'||chr(10)||' ELSIF p_staff THEN'||chr(10)||' IF NOT EXISTS(');
 EXECUTE replace(read_src,read_anchor,' IF NOT public.deal_staff(p_actor) THEN PERFORM public.shipment_actor(p_actor,l.manager_party_id); END IF;');
END $compose$;

REVOKE ALL ON FUNCTION public.staff_opportunities(uuid,uuid,integer,text,text,uuid,uuid,uuid,text),public.staff_active_deals(uuid,uuid,integer,text,text),
 public.staff_shipments(uuid,uuid,integer,text,text,integer,boolean),public.staff_deal(uuid,uuid),public.staff_escrow_statement(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_opportunities(uuid,uuid,integer,text,text,uuid,uuid,uuid,text),public.staff_active_deals(uuid,uuid,integer,text,text),
 public.staff_shipments(uuid,uuid,integer,text,text,integer,boolean),public.staff_deal(uuid,uuid),public.staff_escrow_statement(uuid,uuid,uuid,integer) TO shehnat_api_staff_review;
COMMIT;
