BEGIN;
-- New read-only functions; earlier migration bytes and legacy interfaces remain unchanged.
-- Explicit historical progress requires an owned contribution in that exact version.
CREATE FUNCTION public.investor_holding_progress(p_actor uuid,p_listing uuid,p_version uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v_id uuid; p_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT v.id INTO v_id FROM public.listing_versions v WHERE v.id=p_version AND v.listing_id=p_listing
 AND EXISTS(SELECT 1 FROM public.contributions c WHERE c.party_id=p_id AND c.source='investor' AND c.listing_id=p_listing AND c.listing_version_id=v.id);
 IF v_id IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT jsonb_build_object('listingId',p_listing,'listingVersionId',v.id,'expectedCostCents',v.funding_target_cents::text,'expectedSaleCents',v.expected_sale_cents::text,'originalCycleDays',v.cycle_days,'effectiveCycleDays',public.shipment_effective_cycle(v.id),'schedule',public.shipment_schedule(v.id),'paidExpenseCents',f.paid_expense_cents::text,'receivedSaleCents',f.received_sale_cents::text,'stage',coalesce(lp.derived_stage,0),'shipments',coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'name',sh.name,'plannedStartDays',sh.planned_start_days,'collection',public.sale_collection_projection(sh.id),'stage',coalesce(sp.derived_stage,0),'milestones',coalesce((SELECT jsonb_agg(jsonb_build_object('stage',st.stage_no,'recordedAt',h.created_at) ORDER BY st.stage_no) FROM public.shipment_stage_history h JOIN public.shipment_stages st ON st.id=h.stage_id WHERE h.shipment_id=sh.id),'[]'::jsonb)) ORDER BY sh.shipment_number) FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=v.id),'[]'::jsonb)) INTO result FROM public.listing_versions v JOIN public.listing_trade_finance_summary f ON f.listing_version_id=v.id LEFT JOIN public.listing_progress lp ON lp.listing_version_id=v.id WHERE v.id=v_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.investor_holding_progress(uuid,uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_holding_progress(uuid,uuid,uuid) TO shehnat_api_trade;

-- Scope every allocation to its contribution owner, retain the exact historical version,
-- and exclude draft/nonposted allocations. Fingerprint all own rows, not just the current page.
CREATE FUNCTION public.investor_posted_returns_page(p_actor uuid,p_offset integer,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; items jsonb; fingerprint text;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 WITH own AS MATERIALIZED (
  SELECT a.id allocation_id,c.listing_id,c.listing_version_id,c.id contribution_id,a.capital_cents::text,a.profit_loss_cents::text,a.payout_cents::text,s.posted_at
  FROM public.settlements s JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id
  JOIN public.contributions c ON c.id=a.contribution_id
  WHERE s.status='posted' AND s.ledger_transaction_id IS NOT NULL AND c.party_id=p_id AND c.source='investor'
 ), page AS (
  SELECT o.allocation_id,o.listing_id,o.listing_version_id,o.contribution_id,o.capital_cents,o.profit_loss_cents,o.payout_cents,o.posted_at
  FROM own o ORDER BY o.posted_at DESC,o.allocation_id DESC OFFSET p_offset LIMIT p_limit+1
 )
 SELECT coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.posted_at DESC,q.allocation_id DESC) FROM page q),'[]'::jsonb),
  (SELECT encode(sha256(convert_to(coalesce(string_agg(encode(sha256(convert_to(to_jsonb(o)::text,'UTF8')),'hex'),'' ORDER BY o.posted_at DESC,o.allocation_id DESC),''),'UTF8')),'hex') FROM own o)
 INTO items,fingerprint;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit,'snapshot',fingerprint);
END $$;
REVOKE ALL ON FUNCTION public.investor_posted_returns_page(uuid,integer,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_posted_returns_page(uuid,integer,integer) TO shehnat_api_trade;

-- Keyset pagination uses an owned request anchor. No initiation, external status
-- attestation, provider call, posting or new write capability is introduced.
CREATE FUNCTION public.investor_top_up_history_page(p_actor uuid,p_before uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; anchor_time timestamptz; records jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT r.created_at INTO anchor_time FROM public.payment_requests r WHERE r.party_id=p_id AND r.id=p_before;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb)
 INTO records FROM (
  SELECT r.id,r.amount_cents::text,r.currency_code,r.status,r.created_at,r.expires_at
  FROM public.payment_requests r WHERE r.party_id=p_id
   AND (p_before IS NULL OR (r.created_at,r.id)<(anchor_time,p_before))
  ORDER BY r.created_at DESC,r.id DESC LIMIT 51
 ) q;
 RETURN jsonb_build_object('currency','USD','initiationEnabled',false,'unavailableReason','payment_provider_not_configured',
  'items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
  'hasMore',jsonb_array_length(records)>50,
  'nextCursor',CASE WHEN jsonb_array_length(records)>50 THEN records->49->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.investor_top_up_history_page(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_top_up_history_page(uuid,uuid) TO shehnat_api_trade;
COMMIT;
