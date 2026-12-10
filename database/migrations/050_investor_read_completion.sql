BEGIN;
-- Read-only, actor-scoped projection; no settlement draft, counterparty,
-- evidence, individual investor or ledger account data is exposed.
CREATE FUNCTION public.investor_listing_progress(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v_id uuid; p_id uuid; result jsonb;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT l.approved_version_id INTO v_id FROM public.listings l WHERE l.id=p_listing AND (
 EXISTS(SELECT 1 FROM public.contributions c WHERE c.listing_id=l.id AND c.party_id=p_id AND c.source='investor')
 OR (l.status='live' AND EXISTS(SELECT 1 FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id WHERE p.id=p_id AND p.status='active' AND p.kyc_status='approved' AND r.role_code='investor' AND r.status='active' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=p.residence_country_id AND x.restriction_type IN ('investment','all') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL))));
 IF v_id IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT jsonb_build_object('listingId',p_listing,'expectedCostCents',v.funding_target_cents::text,'expectedSaleCents',v.expected_sale_cents::text,'paidExpenseCents',f.paid_expense_cents::text,'receivedSaleCents',f.received_sale_cents::text,'stage',coalesce(lp.derived_stage,0),'shipments',coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'name',sh.name,'plannedStartDays',sh.planned_start_days,'stage',coalesce(sp.derived_stage,0),'milestones',coalesce((SELECT jsonb_agg(jsonb_build_object('stage',st.stage_no,'recordedAt',h.created_at) ORDER BY st.stage_no) FROM public.shipment_stage_history h JOIN public.shipment_stages st ON st.id=h.stage_id WHERE h.shipment_id=sh.id),'[]'::jsonb)) ORDER BY sh.shipment_number) FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=v.id),'[]'::jsonb)) INTO result FROM public.listing_versions v JOIN public.listing_trade_finance_summary f ON f.listing_version_id=v.id LEFT JOIN public.listing_progress lp ON lp.listing_version_id=v.id WHERE v.id=v_id;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.investor_listing_progress(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_listing_progress(uuid,uuid) TO shehnat_api_trade;
CREATE FUNCTION public.investor_posted_returns(p_actor uuid,p_offset integer,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; items jsonb;
BEGIN
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 OR p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.posted_at DESC,q.allocation_id DESC),'[]'::jsonb) INTO items FROM (
 SELECT a.id allocation_id,c.listing_id,c.id contribution_id,a.capital_cents::text,a.profit_loss_cents::text,a.payout_cents::text,s.posted_at
 FROM public.settlements s JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id JOIN public.contributions c ON c.id=a.contribution_id
 WHERE s.status='posted' AND s.ledger_transaction_id IS NOT NULL AND c.party_id=p_id AND c.source='investor'
 ORDER BY s.posted_at DESC,a.id DESC OFFSET p_offset LIMIT p_limit+1) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>p_limit THEN items-p_limit ELSE items END,'hasMore',jsonb_array_length(items)>p_limit);
END $$;
REVOKE ALL ON FUNCTION public.investor_posted_returns(uuid,integer,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_posted_returns(uuid,integer,integer) TO shehnat_api_trade;
COMMIT;
