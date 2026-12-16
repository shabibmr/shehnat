BEGIN;
-- Restricted read models. No gate is opened. No payment is executed.
-- Freeze new contributions while a cancellation is open, so the original-source
-- population reviewed by the independent owner cannot grow after proposal.
CREATE FUNCTION public.guard_cancellation_contribution() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM 1 FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.listing_cancellations c WHERE c.listing_id=NEW.listing_id AND c.status IN ('proposed','approved','executed')) THEN
  RAISE EXCEPTION 'cancellation prevents new contribution' USING ERRCODE='40001';
 END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER a_guard_cancellation_contribution BEFORE INSERT ON public.contributions
 FOR EACH ROW EXECUTE FUNCTION public.guard_cancellation_contribution();
CREATE FUNCTION public.admin_contribution_evidence(p_listing uuid)
RETURNS TABLE(listing_id uuid,contribution_id uuid,source text,source_account_id uuid,amount_cents bigint,original_journal_id uuid,original_matched boolean,refund_id uuid,refund_cents bigint,refund_journal_id uuid,refund_matched boolean)
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT c.listing_id,c.id,c.source,c.source_account_id,c.amount_cents,c.ledger_transaction_id,
 coalesce(sa.kind=CASE WHEN c.source='treasury' THEN 'treasury' ELSE 'wallet' END AND t.status='posted' AND t.kind='listing_'||c.source||'_funding'
 AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=c.source_account_id AND e.amount_cents=-c.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=esc.id AND e.amount_cents=c.amount_cents),false),
 r.id,r.amount_cents,r.ledger_transaction_id,
 CASE WHEN r.id IS NULL THEN NULL ELSE coalesce(r.amount_cents=c.amount_cents AND rt.status='posted' AND rt.kind='listing_contribution_refund' AND rt.reverses_transaction_id=c.ledger_transaction_id
 AND EXISTS(SELECT 1 FROM public.listing_cancellations x WHERE x.listing_id=c.listing_id AND x.status='executed' AND rt.reference=x.id::text)
 AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=rt.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=rt.id AND e.account_id=c.source_account_id AND e.amount_cents=r.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=rt.id AND e.account_id=esc.id AND e.amount_cents=-r.amount_cents),false) END
 FROM public.contributions c
 JOIN public.ledger_accounts sa ON sa.id=c.source_account_id
 LEFT JOIN public.ledger_accounts esc ON esc.listing_id=c.listing_id AND esc.kind='escrow'
 LEFT JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id
 LEFT JOIN public.contribution_refunds r ON r.contribution_id=c.id AND r.listing_id=c.listing_id
 LEFT JOIN public.ledger_transactions rt ON rt.id=r.ledger_transaction_id
 WHERE p_listing IS NULL OR c.listing_id=p_listing
$$;
CREATE FUNCTION public.staff_cancellation_discovery(p_actor uuid,p_offset integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."listingId"),'[]') INTO items FROM (
  SELECT l.id "listingId",l.listing_number "listingNumber",v.name "listingName",l.status "listingStatus",r.status "requestStatus"
  FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id
  LEFT JOIN LATERAL (SELECT x.status FROM public.listing_cancellations x WHERE x.listing_id=l.id ORDER BY (x.status IN ('proposed','approved','executed')) DESC,x.created_at DESC,x.id DESC LIMIT 1) r ON true
  WHERE l.status IN ('approved','live','cancelled') OR EXISTS(SELECT 1 FROM public.listing_cancellations x WHERE x.listing_id=l.id)
  ORDER BY l.id OFFSET p_offset LIMIT 101
 ) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100);
END $$;
CREATE FUNCTION public.staff_cancellation_review(p_actor uuid,p_listing uuid,p_offset integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; r public.listing_cancellations%ROWTYPE; items jsonb; gross numeric; refunded numeric; n bigint; bad bigint; refund_count bigint; esc numeric; gate boolean; funding_clean boolean; independent boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.listing_cancellations x WHERE x.listing_id=l.id ORDER BY (x.status IN ('proposed','approved','executed')) DESC,x.created_at DESC,x.id DESC LIMIT 1;
 SELECT coalesce(sum(e.amount_cents),0),coalesce(sum(e.refund_cents),0),count(*),count(*) FILTER(WHERE NOT e.original_matched OR (e.refund_id IS NOT NULL AND e.refund_matched IS DISTINCT FROM true)),count(e.refund_id)
 INTO gross,refunded,n,bad,refund_count FROM public.admin_contribution_evidence(l.id) e;
 SELECT b.balance_cents INTO esc FROM public.ledger_balances b JOIN public.ledger_accounts a ON a.id=b.account_id WHERE a.listing_id=l.id AND a.kind='escrow';
 gate:=public.cancellation_enabled() AND public.internal_funding_enabled();
 funding_clean:=bad=0 AND refund_count=0 AND esc IS NOT NULL AND esc=gross;
 independent:=coalesce(public.common_is_owner(p_actor) AND r.requested_by<>p_actor,false);
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."contributionId"),'[]') INTO items FROM (
 SELECT e.contribution_id "contributionId",e.source,e.source_account_id "sourceAccountId",e.amount_cents::text "amountCents",e.original_journal_id "originalJournalId",e.original_matched "originalMatched",
 e.refund_id "refundId",e.refund_cents::text "refundCents",e.refund_journal_id "refundJournalId",e.refund_matched "refundMatched"
 FROM public.admin_contribution_evidence(l.id) e ORDER BY e.contribution_id OFFSET p_offset LIMIT 101) q;
 RETURN jsonb_build_object('listingId',l.id,'listingVersion',l.version,'listingStatus',l.status,'executionEnabled',gate,
 'request',CASE WHEN r.id IS NULL THEN NULL ELSE jsonb_build_object('id',r.id,'version',r.version,'listingVersion',r.listing_version,'status',r.status,'requestedBy',r.requested_by,'decidedBy',r.decided_by,'reason',r.reason,'decisionReason',r.decision_reason,'createdAt',r.created_at,'executedAt',r.executed_at) END,
 'grossCents',gross::text,'refundedCents',refunded::text,'escrowCents',esc::text,'contributionCount',n::text,'unmatchedCount',bad::text,'refundCount',refund_count::text,
 'actions',jsonb_build_object('propose',l.status IN ('approved','live') AND funding_clean AND (r.id IS NULL OR r.status='rejected'),
 'approve',coalesce(independent AND r.status='proposed' AND r.listing_version=l.version AND funding_clean AND l.status IN ('approved','live'),false),
 'reject',coalesce(independent AND r.status='proposed',false),
 'execute',coalesce(independent AND r.status='approved' AND r.listing_version=l.version AND funding_clean AND gate AND l.status IN ('approved','live'),false)),
 'items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.staff_treasury_exposure(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE gross numeric; refunds numeric; settled numeric; bad bigint; treasury numeric; reserve numeric;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 WITH checked AS (
 SELECT e.*,s.status settlement_status,
 coalesce(s.status='posted' AND e.refund_id IS NULL AND a.capital_cents=e.amount_cents AND t.status='posted',false) settled_match
 FROM public.admin_contribution_evidence(NULL) e
 LEFT JOIN public.settlements s ON s.listing_id=e.listing_id
 LEFT JOIN public.settlement_allocations a ON a.settlement_version_id=s.approved_version_id AND a.contribution_id=e.contribution_id
 LEFT JOIN public.ledger_transactions t ON t.id=s.ledger_transaction_id
 WHERE e.source='treasury')
 SELECT coalesce(sum(amount_cents),0),coalesce(sum(refund_cents),0),coalesce(sum(amount_cents) FILTER(WHERE settled_match),0),
 count(*) FILTER(WHERE NOT original_matched OR (refund_id IS NOT NULL AND refund_matched IS DISTINCT FROM true) OR (settlement_status='posted' AND NOT settled_match))
 INTO gross,refunds,settled,bad FROM checked;
 SELECT sum(balance_cents) INTO treasury FROM public.ledger_balances WHERE kind='treasury';
 SELECT sum(balance_cents) INTO reserve FROM public.ledger_balances WHERE kind='reserve';
 RETURN jsonb_build_object('grossContributionCents',gross::text,'refundCents',refunds::text,'postedSettlementPrincipalCents',settled::text,
 'outstandingPrincipalCents',CASE WHEN bad=0 AND gross>=refunds+settled THEN (gross-refunds-settled)::text ELSE NULL END,
 'unmatchedCount',bad::text,'treasuryBalanceCents',treasury::text,'reserveBalanceCents',reserve::text,
 'coverage','recorded_principal_only_not_certified','asOf',statement_timestamp());
END $$;
CREATE FUNCTION public.staff_operations_overdue(p_actor uuid,p_offset integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN RAISE EXCEPTION 'invalid offset' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."listingId",q."shipmentId"),'[]') INTO items FROM (
 SELECT l.id "listingId",v.name "listingName",s.id "shipmentId",s.name "shipmentName",
 coalesce((sch.value->>'late')::boolean,false) "listingLate",sch.value->>'revisedExpectedAt' "listingExpectedAt",
 step.late_count::text "lateStepCount",step.earliest "earliestLateStepAt"
 FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id
 JOIN public.shipments s ON s.listing_version_id=v.id
 CROSS JOIN LATERAL (SELECT public.shipment_schedule(v.id) value) sch
 CROSS JOIN LATERAL (SELECT count(*) FILTER(WHERE (x->>'late')::boolean IS TRUE) late_count,
 min((x->>'expectedEndAt')::timestamptz) FILTER(WHERE (x->>'late')::boolean IS TRUE) earliest FROM jsonb_array_elements(public.shipment_step_schedule(s.id)) x) step
 WHERE l.status='live' AND (coalesce((sch.value->>'late')::boolean,false) OR step.late_count>0)
 ORDER BY l.id,s.id OFFSET p_offset LIMIT 101
 ) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'asOf',statement_timestamp(),'basis','server_effective_schedule');
END $$;
REVOKE ALL ON FUNCTION public.guard_cancellation_contribution(),public.admin_contribution_evidence(uuid),public.staff_cancellation_discovery(uuid,integer),public.staff_cancellation_review(uuid,uuid,integer),public.staff_treasury_exposure(uuid),public.staff_operations_overdue(uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_cancellation_discovery(uuid,integer),public.staff_cancellation_review(uuid,uuid,integer),public.staff_treasury_exposure(uuid),public.staff_operations_overdue(uuid,integer) TO shehnat_api_trade;
COMMIT;
