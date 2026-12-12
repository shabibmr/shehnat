BEGIN;
-- Provisional 080. Read-only accounting aggregates, not availability forecasts.
CREATE FUNCTION public.staff_treasury_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('treasuryBalanceCents',(SELECT coalesce(sum(b.balance_cents),0)::text FROM public.ledger_balances b WHERE b.kind='treasury'),
 'fundingStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.funding_requests GROUP BY status) q),'{}'::jsonb),
 'proposedRequestCents',(SELECT coalesce(sum(amount_cents),0)::text FROM public.funding_requests WHERE status='proposed'),
 'approvedRequestCents',(SELECT coalesce(sum(amount_cents),0)::text FROM public.funding_requests WHERE status='approved'),
 'grossExecutedContributionCents',(SELECT coalesce(sum(amount_cents),0)::text FROM public.contributions WHERE source='treasury'),
 'asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.staff_financial_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('accountBalancesCents',coalesce((SELECT jsonb_object_agg(kind,amount::text) FROM (SELECT kind,sum(balance_cents) amount FROM public.ledger_balances WHERE kind<>'external' GROUP BY kind) q),'{}'::jsonb),
 'withdrawalStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.withdrawals GROUP BY status) q),'{}'::jsonb),
 'reconciliationStatus','not_certified','asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.own_broker_overview(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='manager' AND r.status='active' JOIN public.manager_profiles m ON m.party_id=p.id
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.released_at IS NULL AND x.effective_from<=statement_timestamp() AND (x.effective_to IS NULL OR x.effective_to>statement_timestamp()));
 IF pid IS NULL THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('listingStatuses',coalesce((SELECT jsonb_object_agg(status,n::text) FROM (SELECT status,count(*) n FROM public.listings WHERE manager_party_id=pid GROUP BY status) q),'{}'::jsonb),
 'liveShipmentStages',coalesce((SELECT jsonb_object_agg(stage,n::text) FROM (SELECT p.derived_stage::text stage,count(*) n FROM public.shipment_progress p JOIN public.listings l ON l.approved_version_id=p.listing_version_id WHERE l.manager_party_id=pid AND l.status='live' GROUP BY p.derived_stage) q),'{}'::jsonb),
 'amendmentAware',false,'asOf',statement_timestamp());
END $$;
REVOKE ALL ON FUNCTION public.staff_treasury_overview(uuid),public.staff_financial_overview(uuid),public.own_broker_overview(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_treasury_overview(uuid),public.staff_financial_overview(uuid),public.own_broker_overview(uuid) TO shehnat_api_trade;
COMMIT;
