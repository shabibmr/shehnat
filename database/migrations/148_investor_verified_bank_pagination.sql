BEGIN;
-- Additive read-only projection. Preserve migration 070 and its legacy API.
-- Stable UUID order is independent of changes to default-account preference.
CREATE FUNCTION public.investor_withdrawal_options_page(p_actor uuid,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; banks jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO banks
 FROM (SELECT b.id,b.bank_name,b.account_last_four,b.version,b.is_default
 FROM public.party_bank_accounts b WHERE b.party_id=pt AND b.is_active AND b.verification_status='verified'
 AND (p_after IS NULL OR b.id>p_after)
 AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=b.bank_country_id
 AND x.restriction_type IN ('banking','all') AND x.effective_from<=now()
 AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL)
 ORDER BY b.id LIMIT 101) q;
 more:=jsonb_array_length(banks)>100;
 RETURN jsonb_build_object('requestEnabled',public.withdrawal_requests_enabled(),
 'externalPayoutEnabled',false,'maxAmountCents','1000000000',
 'banks',CASE WHEN more THEN banks-100 ELSE banks END,
 'hasMoreBanks',more,'nextBankCursor',CASE WHEN more THEN banks->99->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.investor_withdrawal_options_page(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_withdrawal_options_page(uuid,uuid) TO shehnat_api_trade;
COMMIT;
