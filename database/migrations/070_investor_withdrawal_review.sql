BEGIN;
-- Existing withdrawal rule and gate remain authoritative. No bank write or payout grant.
CREATE FUNCTION public.investor_withdrawal_options(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; banks jsonb;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.is_default DESC,q.id),'[]'::jsonb) INTO banks
 FROM (SELECT b.id,b.bank_name,b.account_last_four,b.version,b.is_default
 FROM public.party_bank_accounts b WHERE b.party_id=pt AND b.is_active AND b.verification_status='verified'
 AND NOT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=b.bank_country_id
 AND x.restriction_type IN ('banking','all') AND x.effective_from<=now()
 AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL)
 ORDER BY b.is_default DESC,b.id LIMIT 101) q;
 RETURN jsonb_build_object('requestEnabled',public.withdrawal_requests_enabled(),
 'externalPayoutEnabled',false,'maxAmountCents','1000000000',
 'banks',CASE WHEN jsonb_array_length(banks)>100 THEN banks-100 ELSE banks END,
 'hasMoreBanks',jsonb_array_length(banks)>100);
END $$;
CREATE FUNCTION public.investor_withdrawal_reviewed(p_actor uuid,p_bank uuid,p_version integer,p_amount bigint,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; prior public.withdrawals%ROWTYPE;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 1000000000
 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid withdrawal' USING ERRCODE='22023'; END IF;
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT * INTO prior FROM public.withdrawals WHERE requested_by=p_actor AND request_key=p_key;
 IF FOUND THEN
  IF prior.bank_account_id<>p_bank OR prior.amount_cents<>p_amount OR prior.bank_version IS DISTINCT FROM p_version
  THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN public.withdrawal_request(p_actor,p_bank,p_amount,p_key);
 END IF;
 IF NOT public.withdrawal_requests_enabled() THEN RAISE EXCEPTION 'withdrawal requests disabled' USING ERRCODE='55000'; END IF;
 PERFORM 1 FROM public.party_bank_accounts WHERE id=p_bank AND party_id=pt AND is_active
 AND verification_status='verified' AND version=p_version FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'bank review changed' USING ERRCODE='40001'; END IF;
 RETURN public.withdrawal_request(p_actor,p_bank,p_amount,p_key);
END $$;
REVOKE ALL ON FUNCTION public.investor_withdrawal_options(uuid),public.investor_withdrawal_reviewed(uuid,uuid,integer,bigint,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_withdrawal_options(uuid),public.investor_withdrawal_reviewed(uuid,uuid,integer,bigint,text) TO shehnat_api_trade;
COMMIT;
