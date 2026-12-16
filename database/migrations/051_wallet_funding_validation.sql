BEGIN;
CREATE OR REPLACE FUNCTION fund_listing(p_listing uuid,p_actor uuid,p_source text,p_amount bigint,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; p uuid; w uuid; esc uuid; jid uuid; cid uuid; prior record; key text; raised numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF p_source IS NULL OR p_source NOT IN ('manager','investor') OR p_amount IS NULL OR p_amount<=0 OR p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid funding command'; END IF;
 SELECT pt.id INTO p FROM public.parties pt JOIN public.users u ON u.id=pt.user_id WHERE pt.user_id=p_actor AND u.account_type='customer' AND u.status='active' FOR UPDATE OF pt FOR SHARE OF u;
 IF p IS NULL THEN RAISE EXCEPTION 'party required'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing missing'; END IF;
 key:='fund:'||p_actor||':'||p_key;
 PERFORM pg_advisory_xact_lock(hashtextextended(key,0));
 SELECT c.id,c.listing_id,c.source,c.party_id,c.amount_cents,c.ledger_transaction_id INTO prior FROM public.contributions c JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id WHERE t.idempotency_key=key;
 IF FOUND THEN
 IF prior.listing_id<>p_listing OR prior.source<>p_source OR prior.party_id<>p OR prior.amount_cents<>p_amount THEN RAISE EXCEPTION 'funding idempotency conflict'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=l.approved_version_id;
 RETURN jsonb_build_object('contributionId',prior.id,'journalId',prior.ledger_transaction_id,'replayed',true,'raisedCents',raised::text,'remainingCents',greatest(v.funding_target_cents-raised,0)::text);
 END IF;
 IF p_source='manager' AND (l.status<>'approved' OR coalesce(public.trade_deposit_deadline(l.id)<=clock_timestamp(),true)) THEN RAISE EXCEPTION 'manager_deposit_unavailable'; END IF;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing not approved'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=l.id AND kind='escrow';
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'funding accounts missing'; END IF;
 -- Journal and contribution validation are atomic; rejection rolls back the journal.
 jid:=public.ledger_post('listing_'||p_source||'_funding',key,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-p_amount)::text),jsonb_build_object('account_id',esc,'amount_cents',p_amount::text)),l.id::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(l.id,v.id,p_source,p,w,p_amount,jid,p_actor) RETURNING id INTO cid;
 IF p_source='manager' THEN UPDATE public.listings SET status='live',live_at=now(),version=version+1 WHERE id=l.id; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.'||p_source||'_funding','contribution',cid);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',l.id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',raised=v.funding_target_cents));
 RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',false,'raisedCents',raised::text,'remainingCents',(v.funding_target_cents-raised)::text);
END $$;
-- Restricted read-only reconciliation of a single listing for active owner.
CREATE FUNCTION public.staff_funding_reconciliation(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; expected numeric; balance numeric; bad bigint; n bigint;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(sum(c.amount_cents-coalesce(r.amount_cents,0)),0),count(*) INTO expected,n FROM public.contributions c LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id WHERE c.listing_id=l.id;
 SELECT b.balance_cents INTO balance FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow';
 SELECT count(*) INTO bad FROM public.contributions c WHERE c.listing_id=l.id AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t JOIN public.ledger_entries e ON e.transaction_id=t.id JOIN public.ledger_accounts a ON a.id=e.account_id WHERE t.id=c.ledger_transaction_id AND t.status='posted' AND a.kind='escrow' AND a.listing_id=l.id AND e.amount_cents=c.amount_cents);
 RETURN jsonb_build_object('listingId',l.id,'status',l.status,'contributionCount',n,'netContributedCents',expected::text,'escrowBalanceCents',balance::text,'unmatchedContributionCount',bad,'fundingOnlyBalanceMatches',CASE WHEN balance IS NULL OR l.status NOT IN ('approved','live') THEN NULL ELSE balance=expected AND bad=0 END);
END $$;
REVOKE ALL ON FUNCTION public.staff_funding_reconciliation(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_funding_reconciliation(uuid,uuid) TO shehnat_api_staff_review;
COMMIT;
