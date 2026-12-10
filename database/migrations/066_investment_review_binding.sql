BEGIN;
-- Binds existing approved terms, not a new financial or legal policy.
CREATE TABLE public.investment_review_receipts (
 contribution_id uuid PRIMARY KEY REFERENCES public.contributions(id),
 listing_version_id uuid NOT NULL REFERENCES public.listing_versions(id),
 rule_version_id uuid NOT NULL REFERENCES public.financial_rule_versions(id),
 review jsonb NOT NULL CHECK(jsonb_typeof(review)='object'),
 acknowledged_at timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER immutable_investment_review BEFORE UPDATE OR DELETE ON public.investment_review_receipts
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_investment_review_truncate BEFORE TRUNCATE ON public.investment_review_receipts FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
REVOKE ALL ON public.investment_review_receipts FROM PUBLIC,shehnat_api_trade,shehnat_funding_commands;
-- Only the owner/internal commands retain access to the old general-purpose primitive.
REVOKE EXECUTE ON FUNCTION public.fund_listing(uuid,uuid,text,bigint,text) FROM PUBLIC,shehnat_api_trade,shehnat_funding_commands;
CREATE FUNCTION public.fund_manager_deposit(p_listing uuid,p_actor uuid,p_amount bigint,p_key text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 9999999999 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid funding command' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND pm.code='listing.create') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN public.fund_listing(p_listing,p_actor,'manager',p_amount,p_key);
END $$;
CREATE FUNCTION public.fund_investor_reviewed(p_listing uuid,p_actor uuid,p_amount bigint,p_key text,p_review jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE party uuid; l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; fr public.financial_rule_versions%ROWTYPE;
 prior record; accepted jsonb; snapshot jsonb; receipt jsonb;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 9999999999 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid funding command' USING ERRCODE='22023'; END IF;
 SELECT pt.id INTO party FROM public.parties pt JOIN public.users u ON u.id=pt.user_id WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' FOR UPDATE OF pt FOR SHARE OF u;
 IF party IS NULL OR NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='investment.create') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing missing' USING ERRCODE='P0002'; END IF;
 -- Same lock order and key namespace as the underlying atomic posting command.
 PERFORM pg_advisory_xact_lock(hashtextextended('fund:'||p_actor||':'||p_key,0));
 SELECT c.id,c.listing_id,c.party_id,c.source,c.amount_cents,c.ledger_transaction_id,r.review INTO prior
 FROM public.contributions c JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id
 LEFT JOIN public.investment_review_receipts r ON r.contribution_id=c.id WHERE t.idempotency_key='fund:'||p_actor||':'||p_key;
 IF FOUND THEN
  IF prior.listing_id<>p_listing OR prior.party_id<>party OR prior.source<>'investor' OR prior.amount_cents<>p_amount
    OR (prior.review->'accepted' IS DISTINCT FROM p_review) THEN RAISE EXCEPTION 'funding idempotency conflict'; END IF;
  RETURN public.fund_listing(p_listing,p_actor,'investor',p_amount,p_key);
 END IF;
 IF p_review IS NULL THEN RAISE EXCEPTION 'investment_review_required' USING ERRCODE='22023'; END IF;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'investment_review_changed' USING ERRCODE='40001'; END IF;
 SELECT * INTO fr FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id FOR SHARE;
 IF NOT FOUND OR fr.status<>'approved' OR fr.effective_from>now() OR (fr.effective_to IS NOT NULL AND fr.effective_to<=now()) THEN RAISE EXCEPTION 'investment_review_changed' USING ERRCODE='40001'; END IF;
 accepted:=jsonb_build_object('listingVersionId',v.id,'ruleCode',fr.code,'ruleRevision',fr.revision,'riskAcknowledged',true);
 IF p_review IS DISTINCT FROM accepted THEN RAISE EXCEPTION 'investment_review_changed' USING ERRCODE='40001'; END IF;
 SELECT jsonb_build_object('accepted',accepted,'fundingTargetCents',v.funding_target_cents::text,'minimumInvestmentCents',v.minimum_investment_cents::text,'investorProfitPct',v.investor_profit_pct::text,'managerCapitalPct',v.manager_capital_pct::text,'shareholderListing',coalesce(sd.shareholder_listing,false),'depositWaived',coalesce(sd.deposit_waived,false),'standInCents',sd.stand_in_cents,'standInBps',sd.stand_in_bps,'shareholderShareBps',sd.shareholder_share_bps,'reserveShareBps',sd.reserve_share_bps)
 INTO snapshot FROM (SELECT 1) q LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id;
 receipt:=public.fund_listing(p_listing,p_actor,'investor',p_amount,p_key);
 INSERT INTO public.investment_review_receipts(contribution_id,listing_version_id,rule_version_id,review)
 VALUES((receipt->>'contributionId')::uuid,v.id,fr.id,snapshot);
 RETURN receipt;
END $$;
REVOKE ALL ON FUNCTION public.fund_manager_deposit(uuid,uuid,bigint,text),public.fund_investor_reviewed(uuid,uuid,bigint,text,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fund_manager_deposit(uuid,uuid,bigint,text),public.fund_investor_reviewed(uuid,uuid,bigint,text,jsonb) TO shehnat_api_trade,shehnat_funding_commands;
COMMIT;
