BEGIN;
-- B01 reservation 7717213614; contract 7716582402.
-- Operator-only, invoker-rights evidence validator. No financial authorization.
CREATE FUNCTION public.v11_shareholder_settlement_source(p_diagnostic uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE;
 x public.settlement_v11_allocation_candidates%ROWTYPE;
 sh public.listing_shareholder_approvals%ROWTYPE;
 v public.listing_versions%ROWTYPE;
 rule public.financial_rule_versions%ROWTYPE;
 c public.contributions%ROWTYPE;
 f public.funding_requests%ROWTYPE;
 t public.ledger_transactions%ROWTYPE;
 esc uuid; current_candidate jsonb; sources jsonb:='[]'::jsonb; result jsonb;
 waiver_count integer:=0; total numeric:=0; treasury_total numeric:=0;
BEGIN
 IF p_diagnostic IS NULL THEN RAISE EXCEPTION 'invalid diagnostic' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=d.listing_version_id AND listing_id=d.listing_id;
 SELECT * INTO STRICT sh FROM public.listing_shareholder_approvals WHERE listing_version_id=v.id;
 SELECT * INTO STRICT rule FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id;
 IF p.listing_id IS DISTINCT FROM d.listing_id OR p.listing_version_id IS DISTINCT FROM v.id
 OR p.diagnostic_hash IS DISTINCT FROM d.evidence_hash OR x.preparation_hash IS DISTINCT FROM p.evidence_hash
 OR sh.rule_version_id IS DISTINCT FROM rule.id OR x.financial_rule_version_id IS DISTINCT FROM rule.id
 OR rule.approved_at IS NULL OR rule.approved_by IS NULL
 OR rule.parameters->'shareholderShareBps' IS DISTINCT FROM to_jsonb(sh.shareholder_share_bps)
 OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'true'::jsonb
 OR x.candidate->>'termsHash' IS DISTINCT FROM encode(sha256(convert_to(v.terms_snapshot::text,'UTF8')),'hex')
 OR x.candidate->>'ruleParametersHash' IS DISTINCT FROM encode(sha256(convert_to(rule.parameters::text,'UTF8')),'hex')
 OR NOT EXISTS(SELECT 1 FROM public.approval_requests a JOIN public.approval_subjects s ON s.id=a.subject_id
 WHERE a.id=sh.approval_request_id AND a.status='approved' AND a.subject_type='listing_review'
 AND s.subject_type='listing_review' AND s.listing_version_id=v.id AND a.requested_by<>sh.approved_by
 AND EXISTS(SELECT 1 FROM public.approval_actions z WHERE z.request_id=a.id AND z.step_id=a.current_step_id AND z.actor_id=sh.approved_by AND z.action='approve'))
 OR (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=sh.approved_by AND a.action='listing.shareholder_locked'
 AND a.entity_type='listing' AND a.entity_id=d.listing_id AND a.details->>'listingVersionId'=v.id::text
 AND a.details->>'approvalRequestId'=sh.approval_request_id::text AND a.details->>'ruleVersionId'=rule.id::text)<>1
 OR NOT EXISTS(SELECT 1 FROM public.settlement_preparation_evidence_reviews z WHERE z.diagnostic_id=d.id
 AND z.evidence_hash=p.evidence_hash AND z.disposition='examined' AND z.reviewed_by<>d.captured_by)
 OR NOT EXISTS(SELECT 1 FROM public.settlement_v11_candidate_reviews z WHERE z.diagnostic_id=d.id
 AND z.candidate_hash=x.candidate_hash AND z.disposition='calculation_checked' AND z.reviewer_id<>x.maker_id)
 THEN RAISE EXCEPTION 'invalid shareholder approval source' USING ERRCODE='23514'; END IF;
 -- Reuse existing snapshot comparison and arithmetic, not the ordinary posting path.
 PERFORM public.assert_v11_settlement_approval_source(d.listing_id,v.id,p.evidence->'snapshot');
 current_candidate:=public.build_settlement_v11_candidate(d.id);
 IF current_candidate IS DISTINCT FROM x.candidate OR x.candidate_hash IS DISTINCT FROM encode(sha256(convert_to(current_candidate::text,'UTF8')),'hex')
 OR current_candidate->'buyerPartyId' IS DISTINCT FROM coalesce(to_jsonb(sh.buyer_party_id),'null'::jsonb)
 OR current_candidate->'shareholderShareBps' IS DISTINCT FROM to_jsonb(sh.shareholder_share_bps)
 OR NOT (current_candidate->'blockers' ? 'related_party_and_sharia_documentary_verification_pending')
 THEN RAISE EXCEPTION 'shareholder candidate conflict' USING ERRCODE='40001'; END IF;
 SELECT id INTO STRICT esc FROM public.ledger_accounts WHERE listing_id=d.listing_id AND kind='escrow' AND party_id IS NULL AND currency_code='USD';
 FOR c IN SELECT * FROM public.contributions WHERE listing_id=d.listing_id ORDER BY id LOOP
  IF c.listing_version_id IS DISTINCT FROM v.id OR c.amount_cents<=0 OR EXISTS(SELECT 1 FROM public.contribution_refunds z WHERE z.contribution_id=c.id)
  THEN RAISE EXCEPTION 'invalid original contributor' USING ERRCODE='23514'; END IF;
  total:=total+c.amount_cents;
  IF c.source<>'treasury' THEN CONTINUE; END IF;
  treasury_total:=treasury_total+c.amount_cents;
  SELECT * INTO STRICT f FROM public.funding_requests WHERE id=c.funding_request_id;
  SELECT * INTO STRICT t FROM public.ledger_transactions WHERE id=c.ledger_transaction_id;
  IF f.listing_id IS DISTINCT FROM d.listing_id OR f.listing_version_id IS DISTINCT FROM v.id
  OR f.status IS DISTINCT FROM 'executed' OR f.amount_cents IS DISTINCT FROM c.amount_cents OR c.party_id IS NOT NULL
  OR f.requested_by IS NOT DISTINCT FROM c.created_by OR t.created_by IS DISTINCT FROM c.created_by
  OR t.kind IS DISTINCT FROM 'listing_treasury_funding' OR t.status IS DISTINCT FROM 'posted'
  OR t.reference IS DISTINCT FROM f.id::text OR t.reverses_transaction_id IS NOT NULL
  OR t.idempotency_key IS DISTINCT FROM (CASE WHEN f.request_type='waiver_stand_in' THEN 'waiver:'||v.id::text ELSE 'treasury:'||f.id::text END)
  OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts a WHERE a.id=c.source_account_id AND a.code='platform:treasury' AND a.kind='treasury' AND a.party_id IS NULL AND a.listing_id IS NULL AND a.currency_code='USD')
  OR (SELECT count(*) FROM public.contributions z WHERE z.funding_request_id=f.id)<>1
  OR (SELECT count(*) FROM public.ledger_entries z WHERE z.transaction_id=t.id)<>2
  OR NOT EXISTS(SELECT 1 FROM public.ledger_entries z WHERE z.transaction_id=t.id AND z.account_id=c.source_account_id AND z.amount_cents=-c.amount_cents)
  OR NOT EXISTS(SELECT 1 FROM public.ledger_entries z WHERE z.transaction_id=t.id AND z.account_id=esc AND z.amount_cents=c.amount_cents)
  OR EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id AND z.status='posted')
  THEN RAISE EXCEPTION 'invalid Treasury funding journal' USING ERRCODE='23514'; END IF;
  IF f.request_type='waiver_stand_in' THEN
   waiver_count:=waiver_count+1;
   IF f.approval_request_id IS DISTINCT FROM sh.approval_request_id OR f.requested_by IS DISTINCT FROM sh.waiver_authorized_by
   OR c.created_by IS DISTINCT FROM sh.approved_by OR f.reason IS DISTINCT FROM sh.waiver_reason
   OR sh.stand_in_cents IS DISTINCT FROM c.amount_cents OR sh.buyer_party_id IS NULL
   OR rule.parameters->'waiverStandInBps' IS DISTINCT FROM to_jsonb(sh.stand_in_bps)
   OR (v.funding_target_cents::numeric*sh.stand_in_bps) IS DISTINCT FROM (c.amount_cents::numeric*10000)
   OR (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=c.created_by AND a.action='listing.waiver_funded'
    AND a.entity_type='contribution' AND a.entity_id=c.id AND a.details->>'listingId'=d.listing_id::text
    AND a.details->>'journalId'=t.id::text AND a.details->>'fundingRequestId'=f.id::text)<>1
   THEN RAISE EXCEPTION 'invalid waiver provenance' USING ERRCODE='23514'; END IF;
  ELSIF f.request_type='overdue_fill' THEN
   IF NOT EXISTS(SELECT 1 FROM public.approval_requests a JOIN public.approval_subjects s ON s.id=a.subject_id
    WHERE a.id=f.approval_request_id AND a.status='approved' AND a.subject_type='treasury_funding'
    AND s.funding_request_id=f.id AND a.requested_by=f.requested_by
    AND EXISTS(SELECT 1 FROM public.approval_actions z WHERE z.request_id=a.id AND z.action='approve' AND z.actor_id<>f.requested_by))
   OR (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=c.created_by AND a.action='treasury.execute'
    AND a.entity_type='funding_request' AND a.entity_id=f.id)<>1
   THEN RAISE EXCEPTION 'invalid overdue provenance' USING ERRCODE='23514'; END IF;
  ELSIF f.request_type='overrun_fill' THEN
   IF NOT EXISTS(SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    JOIN public.shipments s ON s.id=e.shipment_id WHERE o.id=f.overrun_request_id AND o.status='executed'
    AND o.listing_id=d.listing_id AND o.listing_version_id=v.id AND s.listing_version_id=v.id
    AND o.shortfall_cents=c.amount_cents AND o.requested_by=f.requested_by AND o.reason=f.reason
    AND o.approved_by IS NOT NULL AND o.approved_at IS NOT NULL AND o.approved_by NOT IN(o.requested_by,e.created_by)
    AND o.executed_by=c.created_by AND o.executed_at IS NOT NULL AND o.executed_by NOT IN(o.requested_by,e.created_by)
    AND EXISTS(SELECT 1 FROM public.audit_logs a WHERE a.actor_id=o.approved_by AND a.action='overrun.approve' AND a.entity_type='expense_overrun' AND a.entity_id=o.id)
    AND (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=c.created_by AND a.action='overrun.execute'
    AND a.entity_type='expense_overrun' AND a.entity_id=o.id AND a.details->>'contributionId'=c.id::text AND a.details->>'journalId'=t.id::text)=1)
   THEN RAISE EXCEPTION 'invalid overrun provenance' USING ERRCODE='23514'; END IF;
  ELSE RAISE EXCEPTION 'unsupported Treasury provenance' USING ERRCODE='23514'; END IF;
  sources:=sources||jsonb_build_array(jsonb_build_object('requestId',f.id,'type',f.request_type,'contributionId',c.id,'journalId',t.id,'amountCents',c.amount_cents::text,'actorId',c.created_by));
 END LOOP;
 IF total<=0 OR treasury_total<=0 OR total IS DISTINCT FROM (d.evidence->>'capitalCents')::numeric
 OR waiver_count<>(CASE WHEN sh.stand_in_cents IS NULL THEN 0 ELSE 1 END)
 OR EXISTS(SELECT 1 FROM public.funding_requests fr WHERE fr.listing_id=d.listing_id AND fr.status='executed' AND NOT EXISTS(SELECT 1 FROM public.contributions z WHERE z.funding_request_id=fr.id))
 THEN RAISE EXCEPTION 'incomplete shareholder capital source' USING ERRCODE='23514'; END IF;
 result:=jsonb_build_object('diagnosticId',d.id,'listingId',d.listing_id,'listingVersionId',v.id,
 'approvalRequestId',sh.approval_request_id,'financialRuleVersionId',rule.id,'candidateHash',x.candidate_hash,
 'termsHash',current_candidate->'termsHash','ruleParametersHash',current_candidate->'ruleParametersHash',
 'buyerPartyId',sh.buyer_party_id,'managerShareholder',sh.manager_shareholder,'shareholderShareBps',sh.shareholder_share_bps,
 'capitalCents',total::text,'treasuryCapitalCents',treasury_total::text,'fundingSources',sources,
 'originalContributors',p.evidence#>'{snapshot,contributions}','blockers',current_candidate->'blockers',
 'executionEnabled',false,'eligibleForApproval',false);
 RETURN result||jsonb_build_object('sourceDigest',encode(sha256(convert_to(result::text,'UTF8')),'hex'));
END $$;
REVOKE ALL ON FUNCTION public.v11_shareholder_settlement_source(uuid) FROM PUBLIC,shehnat_api_trade;
COMMIT;
