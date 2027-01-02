BEGIN;
-- Owner decisions 2027-01-02 on investments added by staff (ADW-014):
--  * the owner no longer has to approve USD 10,000 and above; a second staff member
--    with treasury.manage still approves every entry. Bank top-ups keep their limit.
--  * the investor's notice says that staff added the investment.
-- Each function is its latest version with only those changes.

CREATE OR REPLACE FUNCTION public.staff_investment_authorizes(p_party uuid,p_listing uuid,p_version uuid,p_amount bigint,p_actor uuid,p_journal uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.staff_investments s JOIN public.ledger_transactions t ON t.idempotency_key='staff-investment:'||s.id
  WHERE t.id=p_journal AND s.status='pending' AND s.party_id=p_party AND s.listing_id=p_listing AND s.listing_version_id=p_version AND s.amount_cents=p_amount
   AND s.recorded_by<>p_actor AND public.staff_holds_permission(p_actor,'treasury.manage'));
$$;

CREATE OR REPLACE FUNCTION public.staff_investment_options(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE investor jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_party IS NOT NULL THEN
  SELECT jsonb_build_object('partyId',p.id,'partyNumber',p.party_number,'displayName',p.display_name,'legalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
   'walletBalanceCents',public.staff_investment_wallet_balance(p.id)::text,'blockedReason',public.staff_investment_party_block(p.id)) INTO investor FROM public.parties p WHERE p.id=p_party;
  IF investor IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 RETURN jsonb_build_object('enabled',public.internal_funding_enabled(),'investor',investor,
  'deals',coalesce((SELECT jsonb_agg(jsonb_build_object('listingId',d.listing_id,'listingVersionId',d.listing_version_id,'number',l.listing_number,'name',v.name,'brokerName',b.display_name,
    'targetCents',v.funding_target_cents::text,'remainingCents',d.remaining_cents::text,'minimumCents',v.minimum_investment_cents::text,'investorProfitPct',v.investor_profit_pct::text,'cycleDays',v.cycle_days,
    'ruleCode',d.rule_code,'ruleRevision',d.rule_revision,'ownDeal',coalesce(d.manager_party_id=p_party,false)) ORDER BY l.live_at DESC,l.id)
   FROM public.staff_investment_open_deals() d JOIN public.listings l ON l.id=d.listing_id JOIN public.listing_versions v ON v.id=d.listing_version_id JOIN public.parties b ON b.id=d.manager_party_id),'[]'::jsonb));
END $$;

CREATE OR REPLACE FUNCTION public.staff_investment_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.staff_investments%ROWTYPE; blocked text; can_decide boolean; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO s FROM public.staff_investments WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF s.status='pending' THEN blocked:=public.staff_investment_block(s.party_id,s.listing_id,s.listing_version_id,s.amount_cents); END IF;
 can_decide:=s.status='pending' AND s.recorded_by<>p_actor;
 SELECT jsonb_build_object('id',s.id,'partyId',p.id,'partyNumber',p.party_number,'partyName',p.display_name,'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
  'listingId',l.id,'listingNumber',l.listing_number,'dealName',v.name,'amountCents',s.amount_cents::text,'status',s.status,'version',s.version,'recordedAt',s.recorded_at,'recordedByYou',s.recorded_by=p_actor,
  'recordedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=s.recorded_by),'decidedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=s.decided_by),
  'consentSignedOn',s.consent_signed_on,'consentMimeType',(SELECT mime_type FROM public.document_versions WHERE id=s.consent_document_version_id),
  'walletBalanceCents',public.staff_investment_wallet_balance(s.party_id)::text,'decidedAt',s.decided_at,'decisionReason',s.decision_reason,
  'transactionId',(SELECT ledger_transaction_id FROM public.contributions WHERE id=s.contribution_id),'enabled',public.internal_funding_enabled(),
  'canDecide',can_decide,'canApprove',can_decide AND blocked IS NULL AND public.internal_funding_enabled(),'blockedReason',blocked)
 INTO result FROM public.parties p,public.listings l,public.listing_versions v WHERE p.id=s.party_id AND l.id=s.listing_id AND v.id=s.listing_version_id;
 RETURN result;
END $$;

CREATE OR REPLACE FUNCTION public.staff_investment_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_consent_confirmed boolean,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.staff_investments%ROWTYPE; v public.listing_versions%ROWTYPE; fr public.financial_rule_versions%ROWTYPE; blocked text; wallet uuid; escrow uuid; journal uuid; cid uuid; raised numeric; result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject') OR p_version IS NULL OR p_version<1 OR length(coalesce(p_reason,''))>1000
  OR (p_action='reject' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO s FROM public.staff_investments WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF s.recorded_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
 IF s.status<>'pending' THEN
  IF s.decided_by=p_actor AND s.status=(CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END) AND s.version=p_version+1 THEN RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',true); END IF;
  RAISE EXCEPTION 'stale staff investment' USING ERRCODE='40001';
 END IF;
 IF s.version<>p_version THEN RAISE EXCEPTION 'stale staff investment' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
  IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled' USING ERRCODE='55000'; END IF;
  IF p_consent_confirmed IS NOT TRUE THEN RAISE EXCEPTION 'consent_confirmation_required' USING ERRCODE='23514'; END IF;
  -- Same lock order as an investor's own funding command: party, deal, then ledger accounts.
  PERFORM 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=s.party_id FOR UPDATE OF p FOR SHARE OF u;
  PERFORM 1 FROM public.listings WHERE id=s.listing_id FOR UPDATE;
  blocked:=public.staff_investment_block(s.party_id,s.listing_id,s.listing_version_id,s.amount_cents);
  IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
  SELECT * INTO STRICT v FROM public.listing_versions WHERE id=s.listing_version_id FOR SHARE;
  SELECT * INTO STRICT fr FROM public.financial_rule_versions WHERE id=s.rule_version_id FOR SHARE;
  SELECT id INTO STRICT wallet FROM public.ledger_accounts WHERE party_id=s.party_id AND kind='wallet';
  SELECT id INTO STRICT escrow FROM public.ledger_accounts WHERE listing_id=s.listing_id AND kind='escrow';
  BEGIN
   journal:=public.ledger_post('listing_investor_funding','staff-investment:'||s.id,jsonb_build_array(
    jsonb_build_object('account_id',wallet,'amount_cents',(-s.amount_cents)::text),jsonb_build_object('account_id',escrow,'amount_cents',s.amount_cents::text)),s.listing_id::text,NULL,p_actor);
  EXCEPTION WHEN raise_exception THEN
   -- A withdrawal can take the money between the check and the account lock.
   IF SQLERRM='insufficient funds' THEN RAISE EXCEPTION 'wallet_too_low' USING ERRCODE='23514'; END IF;
   RAISE;
  END;
  INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by)
  VALUES(s.listing_id,v.id,'investor',s.party_id,wallet,s.amount_cents,journal,p_actor) RETURNING id INTO cid;
  INSERT INTO public.investment_review_receipts(contribution_id,listing_version_id,rule_version_id,review)
  SELECT cid,v.id,fr.id,jsonb_build_object('accepted',jsonb_build_object('listingVersionId',v.id,'ruleCode',fr.code,'ruleRevision',fr.revision,'riskAcknowledged',true),
   'fundingTargetCents',v.funding_target_cents::text,'minimumInvestmentCents',v.minimum_investment_cents::text,'investorProfitPct',v.investor_profit_pct::text,'managerCapitalPct',v.manager_capital_pct::text,
   'shareholderListing',coalesce(sd.shareholder_listing,false),'depositWaived',coalesce(sd.deposit_waived,false),'standInCents',sd.stand_in_cents,'standInBps',sd.stand_in_bps,'shareholderShareBps',sd.shareholder_share_bps,'reserveShareBps',sd.reserve_share_bps,
   'staffInvestment',jsonb_build_object('id',s.id,'consentDocumentVersionId',s.consent_document_version_id,'consentSignedOn',s.consent_signed_on,'recordedBy',s.recorded_by,'approvedBy',p_actor))
  FROM (SELECT 1) q LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id;
  SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=s.listing_id;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','listing.investor_funding','contribution',cid,p_request);
  INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',s.listing_id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',raised=v.funding_target_cents));
 END IF;
 UPDATE public.staff_investments SET status=CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END,version=version+1,decided_by=p_actor,decided_at=now(),decision_reason=nullif(btrim(coalesce(p_reason,'')),''),contribution_id=cid WHERE id=s.id RETURNING * INTO s;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES(p_actor,'user','staff_investment.'||p_action,'staff_investment',s.id,p_request,
  jsonb_build_object('reason',s.decision_reason,'amountCents',s.amount_cents::text,'contributionId',cid));
 RETURN jsonb_build_object('id',s.id,'status',s.status,'version',s.version,'replayed',false);
END $$;

CREATE OR REPLACE FUNCTION public.outbox_dispatch_financial_notice(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; recipient uuid; lid uuid; cid uuid; rev integer; current_rev integer; notice_key text; template text; body jsonb; n public.notifications%ROWTYPE;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF e.aggregate_type='listing' AND e.event_type='listing.funded' THEN
  BEGIN cid:=(e.payload->>'contributionId')::uuid; EXCEPTION WHEN invalid_text_representation THEN RETURN false; END;
  IF cid IS NULL OR e.dedupe_key IS DISTINCT FROM 'contribution:'||cid::text THEN RETURN false; END IF;
  -- Contribution notice only to its own participant; treasury contribution has no customer recipient.
  SELECT c.listing_id,p.user_id INTO lid,recipient FROM public.contributions c JOIN public.parties p ON p.id=c.party_id WHERE c.id=cid AND c.listing_id=e.aggregate_id AND c.source IN ('investor','manager');
 ELSIF e.aggregate_type='listing' AND e.event_type='listing.withdrawn' THEN
  IF e.dedupe_key IS DISTINCT FROM 'listing:'||e.aggregate_id::text||':withdrawn' THEN RETURN false; END IF;
  SELECT l.id,p.user_id INTO lid,recipient FROM public.listings l JOIN public.parties p ON p.id=l.manager_party_id WHERE l.id=e.aggregate_id;
 ELSIF (e.aggregate_type='expense_overrun' AND e.event_type IN ('overrun.approve','overrun.reject','overrun.cancel','overrun.execute')) OR (e.aggregate_type='sale_proceeds_utilization' AND e.event_type IN ('proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed')) THEN
  IF split_part(e.dedupe_key,':',3)!~'^[1-9][0-9]{0,8}$' THEN RETURN false; END IF;
  rev:=split_part(e.dedupe_key,':',3)::integer;
  IF e.aggregate_type='expense_overrun' THEN
   IF e.dedupe_key IS DISTINCT FROM 'overrun:'||e.aggregate_id::text||':'||rev THEN RETURN false; END IF;
   SELECT l.id,p.user_id,o.version INTO lid,recipient,current_rev FROM public.expense_overrun_requests o JOIN public.listings l ON l.id=o.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE o.id=e.aggregate_id;
  ELSE
   IF e.dedupe_key IS DISTINCT FROM 'proceeds:'||e.aggregate_id::text||':'||rev THEN RETURN false; END IF;
   SELECT l.id,p.user_id,u.version INTO lid,recipient,current_rev FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses x ON x.id=u.target_expense_id JOIN public.shipments s ON s.id=x.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id WHERE u.id=e.aggregate_id;
  END IF;
  IF current_rev IS NULL OR rev>current_rev THEN RETURN false; END IF;
 ELSE RETURN false; END IF;
 IF recipient IS NULL OR lid IS NULL OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=recipient AND status='active' AND account_type='customer') THEN RETURN false; END IF;
 -- Historical event notice, deliberately omit mutable status, exact amount, counterparty and reason.
 template:=CASE WHEN e.event_type='listing.funded' AND EXISTS(SELECT 1 FROM public.staff_investments WHERE contribution_id=cid) THEN 'listing.staff_funded' ELSE e.event_type END;
 body:=jsonb_build_object('entityId',e.aggregate_id,'listingId',lid,'eventId',e.id);
 notice_key:='outbox-financial:'||e.id::text;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at) VALUES(recipient,'in_app',template,body,notice_key,'delivered',clock_timestamp()) ON CONFLICT(dedupe_key) DO NOTHING;
 SELECT * INTO n FROM public.notifications WHERE dedupe_key=notice_key;
 IF NOT FOUND OR n.recipient_user_id<>recipient OR n.channel<>'in_app' OR n.template_code<>template OR n.status<>'delivered' OR n.payload IS DISTINCT FROM body THEN RAISE EXCEPTION 'notification identity conflict' USING ERRCODE='23514'; END IF;
 IF NOT public.outbox_finish(p_id,p_token,true,NULL) THEN RAISE EXCEPTION 'lease expired during dispatch' USING ERRCODE='40001'; END IF;
 RETURN true;
END $$;

CREATE OR REPLACE FUNCTION public.investor_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
 RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications
 WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(CASE WHEN q.record_id IS NULL THEN to_jsonb(q)-'record_id' ELSE to_jsonb(q) END ORDER BY q.id DESC),'[]'::jsonb) INTO rows
 FROM (SELECT n.id,n.created_at,n.delivered_at,n.read_at,
  public.notification_record_id(n.template_code,n.payload) AS record_id,
  CASE WHEN n.template_code IN (
   'kyc.submitted','kyc.approved','kyc.rejected','kyc.returned','kyc.renewal_due',
   'manager.submitted','manager.approved','manager.rejected','manager.returned','registration.reopened',
   'listing.approved','listing.review_closed','listing.funded','listing.staff_funded','listing.withdrawn',
   'overrun.approve','overrun.reject','overrun.cancel','overrun.execute',
   'proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed',
   'shipment.activate','shipment.start','shipment.complete','shipment.verify',
   'shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved',
   'expense.proposed','expense.approved','expense.rejected','expense.closed',
   'withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected','withdrawal.paid','withdrawal.failed',
   'contribution.refunded','wallet.topup_credited','wallet.topup_reversed'
  ) THEN n.template_code ELSE 'account_notice' END AS notice
 FROM public.notifications n WHERE n.recipient_user_id=p_actor AND n.channel='in_app'
 AND n.status='delivered' AND (NOT p_unread OR n.read_at IS NULL)
 AND (p_before IS NULL OR n.id<p_before) ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,
 'unreadCount',unread_count::text);
END $$;

COMMIT;
