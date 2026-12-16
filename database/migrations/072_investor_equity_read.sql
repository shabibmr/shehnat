BEGIN;
-- Current owner-assigned shareholder role plus existing eligibility predicate.
CREATE FUNCTION public.investor_equity_eligible(p_actor uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id
 JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active'
 WHERE u.id=p_actor AND public.shareholder_eligible(p.id))
$$;
CREATE FUNCTION public.investor_equity_statement(p_actor uuid,p_before uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; records jsonb;
BEGIN
 IF NOT public.investor_equity_eligible(p_actor) THEN RAISE EXCEPTION 'equity access denied' USING ERRCODE='42501'; END IF;
 SELECT id INTO pt FROM public.parties WHERE user_id=p_actor;
 -- Only posted shareholder distributions belonging to the authenticated beneficiary.
 -- No draft estimates, platform treasury totals, or equity percentage calculations.
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO records
 FROM (SELECT d.id,d.amount_cents::text,s.posted_at,s.ledger_transaction_id
 FROM public.settlement_distributions d JOIN public.settlements s ON s.approved_version_id=d.settlement_version_id
 JOIN public.ledger_transactions j ON j.id=s.ledger_transaction_id AND j.status='posted'
 JOIN public.ledger_accounts a ON a.id=d.destination_account_id AND a.party_id=pt
 WHERE d.beneficiary_party_id=pt AND d.distribution_kind='shareholder_share' AND s.status='posted'
 -- Reconcile the total distribution to this account with the actual posted credit.
 AND (SELECT sum(e.amount_cents) FROM public.ledger_entries e WHERE e.transaction_id=j.id AND e.account_id=a.id)
     = (SELECT sum(x.amount_cents) FROM public.settlement_distributions x WHERE x.settlement_version_id=d.settlement_version_id AND x.destination_account_id=a.id)
 AND a.kind IN ('wallet','compliance_hold')
 AND (p_before IS NULL OR d.id<p_before)
 ORDER BY d.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
 'nextCursor',CASE WHEN jsonb_array_length(records)>50 THEN records->49->>'id' ELSE NULL END,
 'currency','USD','financialExecutionEnabled',false,'capitalStatementAvailable',false);
END $$;
REVOKE ALL ON FUNCTION public.investor_equity_eligible(uuid),public.investor_equity_statement(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_equity_eligible(uuid),public.investor_equity_statement(uuid,uuid) TO shehnat_api_trade;
COMMIT;
