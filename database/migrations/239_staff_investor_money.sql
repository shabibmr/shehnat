BEGIN;
-- ADW-009/010/011: one investor's investments, wallet transactions and statement,
-- for staff who hold treasury.manage. Read-only. Every amount comes from the
-- posted ledger or the record that caused the posting. Dates are UTC days, as shown.

CREATE FUNCTION public.investor_money_group(p_kind text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN p_kind IN ('wallet_topup','wallet_topup_reversal') THEN 'deposit'
  WHEN p_kind IN ('withdrawal_hold','withdrawal_release','withdrawal_payout') THEN 'withdrawal'
  WHEN p_kind IN ('listing_investor_funding','listing_manager_funding') THEN 'investment'
  WHEN p_kind='listing_contribution_refund' THEN 'refund'
  WHEN p_kind IN ('settlement_v11_distribution','settlement_late_recovery') THEN 'payout' ELSE 'other' END;
$$;

-- Posted movements of this party's Wallet, with the deal behind each and the balance after it.
CREATE FUNCTION public.investor_wallet_movements(p_party uuid)
RETURNS TABLE(transaction_id uuid,posted_at timestamptz,kind text,movement_group text,amount_cents bigint,balance_cents numeric,listing_id uuid,reverses_transaction_id uuid)
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT t.id,t.posted_at,t.kind,public.investor_money_group(t.kind),e.amount_cents,sum(e.amount_cents) OVER (ORDER BY t.posted_at,t.id),
  coalesce((SELECT c.listing_id FROM public.contributions c WHERE c.ledger_transaction_id=t.id),
   (SELECT r.listing_id FROM public.contribution_refunds r WHERE r.ledger_transaction_id=t.id),
   (SELECT s.listing_id FROM public.settlements s WHERE s.ledger_transaction_id=t.id),
   (SELECT s.listing_id FROM public.settlement_v11_late_recovery_executions x JOIN public.settlement_v11_late_recovery_candidates k ON k.receipt_id=x.receipt_id JOIN public.settlements s ON s.id=k.settlement_id WHERE x.journal_id=t.id)),
  t.reverses_transaction_id
 FROM public.ledger_accounts a JOIN public.ledger_entries e ON e.account_id=a.id JOIN public.ledger_transactions t ON t.id=e.transaction_id
 WHERE a.party_id=p_party AND a.kind='wallet' AND t.status='posted';
$$;

-- One row per posted result: the settlement of a contribution, or a later recovery for it.
CREATE FUNCTION public.investor_posted_results(p_party uuid)
RETURNS TABLE(contribution_id uuid,listing_id uuid,listing_version_id uuid,posted_at timestamptz,capital_cents bigint,payout_cents bigint,recovery boolean)
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT c.id,c.listing_id,c.listing_version_id,s.posted_at,a.capital_cents,a.payout_cents,false
 FROM public.settlements s JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id JOIN public.contributions c ON c.id=a.contribution_id
 WHERE s.status='posted' AND c.party_id=p_party AND c.source='investor' AND (s.ledger_transaction_id IS NOT NULL
  OR EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts r WHERE r.settlement_id=s.id AND r.settlement_version_id=s.approved_version_id AND r.zero_distribution))
 UNION ALL
 SELECT c.id,c.listing_id,c.listing_version_id,t.posted_at,0,(x.value->>'amount')::bigint,true
 FROM public.settlement_v11_late_recovery_executions e JOIN public.ledger_transactions t ON t.id=e.journal_id AND t.status='posted'
 JOIN public.settlement_v11_late_recovery_candidates k ON k.receipt_id=e.receipt_id
 CROSS JOIN LATERAL jsonb_array_elements(k.candidate->'calculation'->'allocations') x
 JOIN public.contributions c ON c.id=(x.value->>'id')::uuid WHERE c.party_id=p_party AND c.source='investor';
$$;

CREATE FUNCTION public.staff_require_investor_money(p_actor uuid,p_party uuid) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT EXISTS(SELECT 1 FROM public.parties WHERE id=p_party) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
END $$;

-- The approved-terms estimate the Investor app shows: sale less cost, less a 1% fee
-- (half up, never above the gross profit), less the Deal Broker share, by capital.
CREATE FUNCTION public.investor_estimated_profit(p_version uuid,p_capital numeric) RETURNS numeric
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN net>0 THEN div((net-div(net*(1000000-pool),1000000))*p_capital,target) ELSE -div(-net*p_capital,target) END FROM (
  SELECT gross-CASE WHEN gross>0 THEN least(div(sale+50,100),gross) ELSE 0 END net,pool,target FROM (
   SELECT v.expected_sale_cents::numeric-v.funding_target_cents gross,v.expected_sale_cents::numeric sale,v.investor_profit_pct*10000 pool,v.funding_target_cents::numeric target
   FROM public.listing_versions v WHERE v.id=p_version) a) b;
$$;

CREATE FUNCTION public.staff_investor_investments(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.staff_require_investor_money(p_actor,p_party);
 WITH money AS MATERIALIZED (
  SELECT c.listing_id,c.listing_version_id,count(*) n,sum(c.amount_cents) invested,coalesce(sum(r.amount_cents),0) refunded,max(c.created_at) last_at
  FROM public.contributions c LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id
  WHERE c.party_id=p_party AND c.source='investor' GROUP BY 1,2
 ), results AS MATERIALIZED (
  SELECT listing_id,listing_version_id,sum(payout_cents) FILTER (WHERE NOT recovery) payout,sum(capital_cents) capital,coalesce(sum(payout_cents) FILTER (WHERE recovery),0) recovered,min(posted_at) FILTER (WHERE NOT recovery) settled_at
  FROM public.investor_posted_results(p_party) GROUP BY 1,2
 ), deals AS MATERIALIZED (
  SELECT m.*,s.payout,s.capital,coalesce(s.recovered,0) recovered,s.settled_at,m.invested-m.refunded-coalesce(s.capital,0) open_cents
  FROM money m LEFT JOIN results s USING (listing_id,listing_version_id)
 )
 SELECT jsonb_build_object('asOf',statement_timestamp(),
  'totals',(SELECT jsonb_build_object('dealCount',count(*)::text,'investedCents',coalesce(sum(invested),0)::text,'refundedCents',coalesce(sum(refunded),0)::text,
    'openCents',coalesce(sum(open_cents),0)::text,'paidOutCents',coalesce(sum(coalesce(payout,0)+recovered),0)::text,
    'resultCents',coalesce(sum(payout+recovered-capital),0)::text) FROM deals),
  'items',coalesce((SELECT jsonb_agg(to_jsonb(q)-'lastAt' ORDER BY q."lastAt" DESC,q."listingId") FROM (
   SELECT d.listing_id "listingId",l.listing_number "listingNumber",v.name,l.status,b.display_name "brokerName",d.last_at "lastAt",
    d.n::integer "contributionCount",d.invested::text "investedCents",d.refunded::text "refundedCents",d.open_cents::text "openCents",
    CASE WHEN d.open_cents>0 THEN public.investor_estimated_profit(v.id,d.open_cents)::text END "estimatedProfitCents",
    (d.payout+d.recovered)::text "paidOutCents",(d.payout+d.recovered-d.capital)::text "resultCents",d.settled_at "settledAt",
    coalesce(lp.derived_stage,0) "stage",(SELECT name FROM public.shipment_stages WHERE stage_no=coalesce(lp.derived_stage,0)) "stageName",
    public.shipment_schedule(v.id)->>'revisedExpectedAt' "expectedEndAt",coalesce((public.shipment_schedule(v.id)->>'late')::boolean,false) "late",
    coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'name',sh.name,'stageName',(SELECT name FROM public.shipment_stages WHERE stage_no=coalesce(sp.derived_stage,0))) ORDER BY sh.shipment_number)
     FROM public.shipments sh LEFT JOIN public.shipment_progress sp ON sp.shipment_id=sh.id WHERE sh.listing_version_id=v.id),'[]'::jsonb) "shipments"
   FROM deals d JOIN public.listings l ON l.id=d.listing_id JOIN public.listing_versions v ON v.id=d.listing_version_id JOIN public.parties b ON b.id=l.manager_party_id
   LEFT JOIN public.listing_progress lp ON lp.listing_version_id=v.id) q),'[]'::jsonb)) INTO result;
 RETURN result;
END $$;

-- Newest first. The cursor is a transaction of this same Wallet.
CREATE FUNCTION public.staff_investor_transactions(p_actor uuid,p_party uuid,p_from date,p_to date,p_group text,p_listing uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows_v jsonb; totals jsonb; anchor timestamptz; more boolean; items jsonb;
BEGIN
 PERFORM public.staff_require_investor_money(p_actor,p_party);
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_from>p_to OR p_group NOT IN ('deposit','withdrawal','investment','refund','payout','other') THEN RAISE EXCEPTION 'invalid request' USING ERRCODE='22023'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT m.posted_at INTO anchor FROM public.investor_wallet_movements(p_party) m WHERE m.transaction_id=p_before;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid request' USING ERRCODE='22023'; END IF;
 END IF;
 WITH m AS MATERIALIZED (
  SELECT * FROM public.investor_wallet_movements(p_party) x WHERE (p_group IS NULL OR x.movement_group=p_group) AND (p_listing IS NULL OR x.listing_id=p_listing)
   AND (p_from IS NULL OR x.posted_at>=p_from::timestamp AT TIME ZONE 'UTC') AND (p_to IS NULL OR x.posted_at<(p_to+1)::timestamp AT TIME ZONE 'UTC')
 )
 SELECT (SELECT jsonb_build_object('count',count(*)::text,'inCents',coalesce(sum(amount_cents) FILTER (WHERE amount_cents>0),0)::text,'outCents',coalesce(-sum(amount_cents) FILTER (WHERE amount_cents<0),0)::text) FROM m),
  (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."postedAt" DESC,q."transactionId" DESC),'[]'::jsonb) FROM (
   SELECT m.transaction_id "transactionId",m.posted_at "postedAt",m.kind,m.movement_group "group",m.amount_cents::text "amountCents",m.balance_cents::text "balanceAfterCents",m.reverses_transaction_id IS NOT NULL "reversal",
    (SELECT jsonb_build_object('id',l.id,'number',l.listing_number,'name',v.name) FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id WHERE l.id=m.listing_id) "deal"
   FROM m WHERE p_before IS NULL OR (m.posted_at,m.transaction_id)<(anchor,p_before) ORDER BY m.posted_at DESC,m.transaction_id DESC LIMIT p_limit+1) q)
 INTO totals,rows_v;
 more:=jsonb_array_length(rows_v)>p_limit; items:=CASE WHEN more THEN rows_v-p_limit ELSE rows_v END;
 RETURN jsonb_build_object('items',items,'totals',totals,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'transactionId' END);
END $$;

-- Balances, the deposit and withdrawal records, and a check that each kind of
-- record adds up to what the ledger posted. 'other' has no record to compare with.
CREATE FUNCTION public.staff_investor_wallet(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; wallet uuid;
BEGIN
 PERFORM public.staff_require_investor_money(p_actor,p_party);
 SELECT id INTO wallet FROM public.ledger_accounts WHERE party_id=p_party AND kind='wallet';
 WITH posted AS MATERIALIZED (SELECT movement_group g,sum(amount_cents) cents FROM public.investor_wallet_movements(p_party) GROUP BY 1),
 recorded(g,cents) AS (
  SELECT 'deposit',(SELECT coalesce(sum(x.amount_cents),0) FROM public.payment_transactions x JOIN public.payment_requests r ON r.id=x.payment_request_id WHERE r.party_id=p_party AND x.status='credited')
   -(SELECT coalesce(sum(t.amount_cents),0) FROM public.manual_topups t JOIN public.manual_topup_reversals r ON r.topup_id=t.id AND r.status='approved' WHERE t.party_id=p_party)
  UNION ALL SELECT 'withdrawal',-(SELECT coalesce(sum(amount_cents),0) FROM public.fund_holds WHERE party_id=p_party AND hold_type='withdrawal' AND status<>'released')
  UNION ALL SELECT 'investment',-(SELECT coalesce(sum(amount_cents),0) FROM public.contributions WHERE party_id=p_party)
  UNION ALL SELECT 'refund',(SELECT coalesce(sum(r.amount_cents),0) FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id WHERE c.party_id=p_party)
  UNION ALL SELECT 'payout',(SELECT coalesce(sum(d.amount_cents),0) FROM public.settlements s JOIN public.settlement_distributions d ON d.settlement_version_id=s.approved_version_id WHERE s.status='posted' AND d.destination_account_id=wallet)
   +(SELECT coalesce(sum((x.value->>'amount')::bigint),0) FROM public.settlement_v11_late_recovery_executions e JOIN public.settlement_v11_late_recovery_candidates k ON k.receipt_id=e.receipt_id
     CROSS JOIN LATERAL jsonb_array_elements((k.candidate->'calculation'->'allocations')||(k.candidate->'calculation'->'shareholderBeneficiaries')) x WHERE x.value->>'partyId'=p_party::text)
  UNION ALL SELECT 'other',NULL WHERE EXISTS(SELECT 1 FROM posted WHERE g='other')
 )
 SELECT jsonb_build_object('asOf',statement_timestamp(),
  'partyNumber',(SELECT party_number FROM public.parties WHERE id=p_party),'displayName',(SELECT display_name FROM public.parties WHERE id=p_party),
  'walletBalanceCents',(SELECT coalesce(sum(balance_cents),0)::text FROM public.ledger_balances WHERE party_id=p_party AND kind='wallet'),
  'heldCents',(SELECT coalesce(sum(balance_cents),0)::text FROM public.ledger_balances WHERE party_id=p_party AND kind IN ('withdrawal_hold','compliance_hold')),
  'checks',(SELECT jsonb_agg(jsonb_build_object('group',r.g,'recordedCents',r.cents::text,'postedCents',coalesce(p.cents,0)::text,'matches',coalesce(r.cents=coalesce(p.cents,0),false)) ORDER BY array_position(ARRAY['deposit','withdrawal','investment','refund','payout','other'],r.g)) FROM recorded r LEFT JOIN posted p ON p.g=r.g),
  'requests',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q."createdAt" DESC,q.id DESC) FROM (
   SELECT * FROM (
    SELECT t.id,'deposit' "type",t.amount_cents::text "amountCents",CASE WHEN t.reversed_at IS NOT NULL THEN 'reversed' ELSE t.status END status,t.recorded_at "createdAt",t.bank_reference "reference",t.decision_reason "reason" FROM public.manual_topups t WHERE t.party_id=p_party
    UNION ALL SELECT f.id,'deposit',f.amount_cents::text,CASE WHEN f.proof_document_version_id IS NULL THEN 'awaiting_proof' ELSE 'proof_received' END,f.created_at,f.payment_reference,NULL FROM public.investor_funding_requests f WHERE f.party_id=p_party AND f.manual_topup_id IS NULL
    UNION ALL SELECT w.id,'withdrawal',w.amount_cents::text,w.status,w.created_at,(SELECT bank_reference FROM public.withdrawal_payouts o WHERE o.withdrawal_id=w.id),w.decision_reason FROM public.withdrawals w WHERE w.party_id=p_party
   ) u ORDER BY u."createdAt" DESC,u.id DESC LIMIT 50) q),'[]'::jsonb)) INTO result;
 RETURN result;
END $$;

-- The ledger receipt for one movement. Only this investor's own lines are returned.
CREATE FUNCTION public.staff_investor_transaction(p_actor uuid,p_party uuid,p_transaction uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE m record; result jsonb;
BEGIN
 PERFORM public.staff_require_investor_money(p_actor,p_party);
 SELECT * INTO m FROM public.investor_wallet_movements(p_party) x WHERE x.transaction_id=p_transaction;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT jsonb_build_object('transactionId',t.id,'postedAt',t.posted_at,'kind',t.kind,'group',m.movement_group,'amountCents',m.amount_cents::text,'balanceAfterCents',m.balance_cents::text,
  'reversesTransactionId',t.reverses_transaction_id,'reversedByTransactionId',(SELECT r.id FROM public.ledger_transactions r WHERE r.reverses_transaction_id=t.id AND r.status='posted'),
  'deal',(SELECT jsonb_build_object('id',l.id,'number',l.listing_number,'name',v.name) FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id WHERE l.id=m.listing_id),
  'postedBy',(SELECT CASE WHEN u.account_type='staff' THEN coalesce(u.staff_display_name,u.email) ELSE NULL END FROM public.users u WHERE u.id=t.created_by),
  'postedByInvestor',EXISTS(SELECT 1 FROM public.parties p WHERE p.id=p_party AND p.user_id=t.created_by),
  'lines',(SELECT jsonb_agg(jsonb_build_object('account',a.kind,'amountCents',e.amount_cents::text) ORDER BY a.kind) FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=t.id AND a.party_id=p_party),
  'deposit',(SELECT jsonb_build_object('bankReference',x.bank_reference,'payerName',x.payer_name,'receivedOn',x.received_on,'receivingAccount',x.receiving_account_ref) FROM public.manual_topups x
    WHERE x.party_id=p_party AND (x.ledger_transaction_id=t.id OR x.ledger_transaction_id=t.reverses_transaction_id)),
  'withdrawal',(SELECT jsonb_build_object('status',w.status,'bankName',w.bank_name_snapshot,'lastFour',w.bank_last_four_snapshot,'bankReference',o.bank_reference,'sentOn',o.sent_on) FROM public.fund_holds h JOIN public.withdrawals w ON w.fund_hold_id=h.id
    LEFT JOIN public.withdrawal_payouts o ON o.withdrawal_id=w.id WHERE h.party_id=p_party AND t.id IN (h.hold_transaction_id,h.resolution_transaction_id)),
  'result',(SELECT CASE WHEN count(*)>0 THEN jsonb_build_object('capitalCents',sum(a.capital_cents)::text,'profitLossCents',sum(a.profit_loss_cents)::text,'payoutCents',sum(a.payout_cents)::text) END
    FROM public.settlements s JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id JOIN public.contributions c ON c.id=a.contribution_id
    WHERE s.ledger_transaction_id=t.id AND c.party_id=p_party AND c.source='investor')) INTO result
 FROM public.ledger_transactions t WHERE t.id=p_transaction;
 RETURN result;
END $$;

CREATE FUNCTION public.staff_investor_statement(p_actor uuid,p_party uuid,p_from date,p_to date) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE report jsonb; since timestamptz:=p_from::timestamp AT TIME ZONE 'UTC'; until timestamptz:=(p_to+1)::timestamp AT TIME ZONE 'UTC';
BEGIN
 PERFORM public.staff_require_investor_money(p_actor,p_party);
 IF p_from IS NULL OR p_to IS NULL OR p_from>p_to THEN RAISE EXCEPTION 'invalid request' USING ERRCODE='22023'; END IF;
 WITH m AS MATERIALIZED (SELECT * FROM public.investor_wallet_movements(p_party) x WHERE x.posted_at<until),
 deal_lines AS (
  SELECT c.listing_id,c.listing_version_id,c.amount_cents::numeric invested,0::numeric refunded,0::numeric paid,0::numeric result FROM public.contributions c WHERE c.party_id=p_party AND c.source='investor' AND c.created_at>=since AND c.created_at<until
  UNION ALL SELECT c.listing_id,c.listing_version_id,0,r.amount_cents,0,0 FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id WHERE c.party_id=p_party AND c.source='investor' AND r.created_at>=since AND r.created_at<until
  UNION ALL SELECT p.listing_id,p.listing_version_id,0,0,p.payout_cents,p.payout_cents-p.capital_cents FROM public.investor_posted_results(p_party) p WHERE p.posted_at>=since AND p.posted_at<until
 ), deals AS MATERIALIZED (SELECT listing_id,listing_version_id,sum(invested) invested,sum(refunded) refunded,sum(paid) paid,sum(result) result FROM deal_lines GROUP BY 1,2)
 SELECT jsonb_build_object('asOf',statement_timestamp(),'from',p_from,'to',p_to,
  'partyNumber',(SELECT party_number FROM public.parties WHERE id=p_party),'displayName',(SELECT display_name FROM public.parties WHERE id=p_party),
  'openingCents',(SELECT coalesce(sum(amount_cents),0)::text FROM m WHERE posted_at<since),'closingCents',(SELECT coalesce(sum(amount_cents),0)::text FROM m),
  'groups',coalesce((SELECT jsonb_agg(jsonb_build_object('group',g.movement_group,'count',g.n::text,'inCents',g.cin::text,'outCents',g.cout::text) ORDER BY array_position(ARRAY['deposit','withdrawal','investment','refund','payout','other'],g.movement_group)) FROM (
    SELECT movement_group,count(*) n,coalesce(sum(amount_cents) FILTER (WHERE amount_cents>0),0) cin,coalesce(-sum(amount_cents) FILTER (WHERE amount_cents<0),0) cout FROM m WHERE posted_at>=since GROUP BY 1) g),'[]'::jsonb),
  'dealTotals',(SELECT jsonb_build_object('investedCents',coalesce(sum(invested),0)::text,'refundedCents',coalesce(sum(refunded),0)::text,'paidOutCents',coalesce(sum(paid),0)::text,'resultCents',coalesce(sum(result),0)::text) FROM deals),
  'deals',coalesce((SELECT jsonb_agg(jsonb_build_object('listingId',l.id,'listingNumber',l.listing_number,'name',v.name,'investedCents',d.invested::text,'refundedCents',d.refunded::text,'paidOutCents',d.paid::text,'resultCents',d.result::text) ORDER BY l.listing_number,v.revision)
    FROM deals d JOIN public.listings l ON l.id=d.listing_id JOIN public.listing_versions v ON v.id=d.listing_version_id),'[]'::jsonb)) INTO report;
 RETURN report;
END $$;

REVOKE ALL ON FUNCTION public.investor_money_group(text),public.investor_wallet_movements(uuid),public.investor_posted_results(uuid),public.staff_require_investor_money(uuid,uuid),public.investor_estimated_profit(uuid,numeric),
 public.staff_investor_investments(uuid,uuid),public.staff_investor_transactions(uuid,uuid,date,date,text,uuid,uuid,integer),public.staff_investor_wallet(uuid,uuid),public.staff_investor_transaction(uuid,uuid,uuid),public.staff_investor_statement(uuid,uuid,date,date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_investor_investments(uuid,uuid),public.staff_investor_transactions(uuid,uuid,date,date,text,uuid,uuid,integer),public.staff_investor_wallet(uuid,uuid),public.staff_investor_transaction(uuid,uuid,uuid),public.staff_investor_statement(uuid,uuid,date,date) TO shehnat_api_staff_review;
COMMIT;
