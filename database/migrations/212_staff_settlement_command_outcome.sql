BEGIN;
-- Read-only recovery of the original actor's existing durable intent. No mutation,
-- retry, execution, broad journal access, or new financial policy.
CREATE OR REPLACE FUNCTION public.staff_financial_command_outcome(p_actor uuid,p_family text,p_key text,p_kind text,p_target uuid,p_payload jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; j record; state text;
 saved public.settlement_v11_execution_receipts%ROWTYPE; dec public.settlement_v11_financial_decisions%ROWTYPE;
 st public.settlements%ROWTYPE; expected_kind text; result jsonb;
BEGIN
 -- Settlement discovery uses the immutable receipt, never the execution
 -- function. In particular an absent receipt is not a financial rejection.
 IF p_family='settlement' THEN
  PERFORM public.treasury_require_permission(p_actor);
  IF p_key IS NULL OR p_key !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 IF p_family IS NULL OR p_family NOT IN ('sales','overrun') OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$'
 OR p_kind IS NULL OR p_target IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
 OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'invalid command identity' USING ERRCODE='22023'; END IF;
 IF p_family='sales' THEN
  IF p_kind NOT IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision') THEN
   RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023';
  END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.sales_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND public.sales_command_access(x.actor_id,x.kind,x.target_id) IS TRUE;
  IF FOUND THEN p_payload:=public.sales_canonical_payload(p_payload); END IF;
 ELSE
  IF p_kind NOT IN ('proposal','decision') THEN RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023'; END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.overrun_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND (
   (x.kind='proposal' AND (caps->>'operations')::boolean IS TRUE AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=x.target_id))
   OR (x.kind='decision' AND (caps->>'finance')::boolean IS TRUE AND EXISTS(
    SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    WHERE o.id=x.target_id AND x.actor_id<>o.requested_by AND x.actor_id<>e.created_by)));
 END IF;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
 END IF;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN
  RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001';
 END IF;
 IF j.version=1 AND j.outcome IS NULL AND j.completed_at IS NULL THEN state:='prepared';
 ELSIF j.version=2 AND j.completed_at IS NOT NULL AND jsonb_typeof(j.outcome)='object' AND jsonb_typeof(j.outcome->'status')='string' THEN
  state:=CASE WHEN j.outcome->>'status'='abandoned' THEN 'abandoned' ELSE 'recorded' END;
 ELSE RAISE EXCEPTION 'invalid command outcome evidence' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('state',state,'commandId',j.id,'outcome',j.outcome,'executionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) TO shehnat_api_trade;
-- No direct journal/table grant. Existing execution functions and financial gates untouched.
COMMIT;

   OR p_kind IS NULL OR p_kind NOT IN ('execute','shortfall_execute') OR p_target IS NULL
   OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object' OR octet_length(p_payload::text)>16384
   OR jsonb_typeof(p_payload->'candidateHash') IS DISTINCT FROM 'string'
   OR jsonb_typeof(p_payload->'planHash') IS DISTINCT FROM 'string'
   OR p_payload->>'candidateHash' !~ '^[0-9a-f]{64}
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 IF p_family IS NULL OR p_family NOT IN ('sales','overrun') OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$'
 OR p_kind IS NULL OR p_target IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
 OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'invalid command identity' USING ERRCODE='22023'; END IF;
 IF p_family='sales' THEN
  IF p_kind NOT IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision') THEN
   RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023';
  END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.sales_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND public.sales_command_access(x.actor_id,x.kind,x.target_id) IS TRUE;
  IF FOUND THEN p_payload:=public.sales_canonical_payload(p_payload); END IF;
 ELSE
  IF p_kind NOT IN ('proposal','decision') THEN RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023'; END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.overrun_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND (
   (x.kind='proposal' AND (caps->>'operations')::boolean IS TRUE AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=x.target_id))
   OR (x.kind='decision' AND (caps->>'finance')::boolean IS TRUE AND EXISTS(
    SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    WHERE o.id=x.target_id AND x.actor_id<>o.requested_by AND x.actor_id<>e.created_by)));
 END IF;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
 END IF;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN
  RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001';
 END IF;
 IF j.version=1 AND j.outcome IS NULL AND j.completed_at IS NULL THEN state:='prepared';
 ELSIF j.version=2 AND j.completed_at IS NOT NULL AND jsonb_typeof(j.outcome)='object' AND jsonb_typeof(j.outcome->'status')='string' THEN
  state:=CASE WHEN j.outcome->>'status'='abandoned' THEN 'abandoned' ELSE 'recorded' END;
 ELSE RAISE EXCEPTION 'invalid command outcome evidence' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('state',state,'commandId',j.id,'outcome',j.outcome,'executionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) TO shehnat_api_trade;
-- No direct journal/table grant. Existing execution functions and financial gates untouched.
COMMIT;
 OR p_payload->>'planHash' !~ '^[0-9a-f]{64}
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 IF p_family IS NULL OR p_family NOT IN ('sales','overrun') OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$'
 OR p_kind IS NULL OR p_target IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
 OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'invalid command identity' USING ERRCODE='22023'; END IF;
 IF p_family='sales' THEN
  IF p_kind NOT IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision') THEN
   RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023';
  END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.sales_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND public.sales_command_access(x.actor_id,x.kind,x.target_id) IS TRUE;
  IF FOUND THEN p_payload:=public.sales_canonical_payload(p_payload); END IF;
 ELSE
  IF p_kind NOT IN ('proposal','decision') THEN RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023'; END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.overrun_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND (
   (x.kind='proposal' AND (caps->>'operations')::boolean IS TRUE AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=x.target_id))
   OR (x.kind='decision' AND (caps->>'finance')::boolean IS TRUE AND EXISTS(
    SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    WHERE o.id=x.target_id AND x.actor_id<>o.requested_by AND x.actor_id<>e.created_by)));
 END IF;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
 END IF;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN
  RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001';
 END IF;
 IF j.version=1 AND j.outcome IS NULL AND j.completed_at IS NULL THEN state:='prepared';
 ELSIF j.version=2 AND j.completed_at IS NOT NULL AND jsonb_typeof(j.outcome)='object' AND jsonb_typeof(j.outcome->'status')='string' THEN
  state:=CASE WHEN j.outcome->>'status'='abandoned' THEN 'abandoned' ELSE 'recorded' END;
 ELSE RAISE EXCEPTION 'invalid command outcome evidence' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('state',state,'commandId',j.id,'outcome',j.outcome,'executionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) TO shehnat_api_trade;
-- No direct journal/table grant. Existing execution functions and financial gates untouched.
COMMIT;

   OR p_payload IS DISTINCT FROM jsonb_build_object('candidateHash',p_payload->'candidateHash','planHash',p_payload->'planHash')
  THEN RAISE EXCEPTION 'invalid settlement command identity' USING ERRCODE='22023'; END IF;
  SELECT * INTO saved FROM public.settlement_v11_execution_receipts
   WHERE diagnostic_id=p_key::uuid AND executed_by=p_actor;
  IF NOT FOUND THEN
   RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
  END IF;
  SELECT * INTO STRICT dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=saved.diagnostic_id;
  SELECT * INTO STRICT st FROM public.settlements WHERE id=saved.settlement_id;
  IF dec.decision IS DISTINCT FROM 'approve_settlement'
   OR dec.listing_id IS DISTINCT FROM saved.listing_id OR st.listing_id IS DISTINCT FROM saved.listing_id
   OR dec.listing_version_id IS DISTINCT FROM st.listing_version_id
   OR dec.candidate_hash IS DISTINCT FROM saved.candidate_hash OR dec.plan_hash IS DISTINCT FROM saved.plan_hash
   OR st.status IS DISTINCT FROM 'posted' OR st.approved_version_id IS DISTINCT FROM saved.settlement_version_id
   OR st.ledger_transaction_id IS DISTINCT FROM saved.journal_id OR st.posted_at IS DISTINCT FROM saved.executed_at
   OR saved.zero_distribution IS DISTINCT FROM (saved.journal_id IS NULL)
  THEN RAISE EXCEPTION 'invalid settlement outcome evidence' USING ERRCODE='23514'; END IF;
  IF NOT (dec.plan ? 'settlementScope') THEN expected_kind:='execute';
  ELSIF dec.plan->>'settlementScope'='approved_original_partial_shortfall' THEN expected_kind:='shortfall_execute';
  ELSE RAISE EXCEPTION 'unsupported settlement outcome scope' USING ERRCODE='23514'; END IF;
  IF p_target IS DISTINCT FROM saved.diagnostic_id OR p_kind IS DISTINCT FROM expected_kind
   OR p_payload->>'candidateHash' IS DISTINCT FROM saved.candidate_hash
   OR p_payload->>'planHash' IS DISTINCT FROM saved.plan_hash
  THEN RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001'; END IF;
  -- Historical execution result, not a claim about the current listing state.
  result:=jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'planHash',saved.plan_hash,
   'settlementId',saved.settlement_id,'settlementVersionId',saved.settlement_version_id,'journalId',saved.journal_id,
   'zeroDistribution',saved.zero_distribution,'executedAt',saved.executed_at,'status','posted');
  IF expected_kind='shortfall_execute' THEN
   result:=result||jsonb_build_object('listingStatus','live','stage',5,'listingClosureAuthorized',false);
  ELSE
   result:=result||jsonb_build_object('listingStatus','completed','stage',6);
  END IF;
  RETURN jsonb_build_object('state','recorded','commandId',saved.diagnostic_id,'outcome',result,'executionAuthorized',false);
 END IF;
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 IF p_family IS NULL OR p_family NOT IN ('sales','overrun') OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$'
 OR p_kind IS NULL OR p_target IS NULL OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
 OR octet_length(p_payload::text)>16384 THEN RAISE EXCEPTION 'invalid command identity' USING ERRCODE='22023'; END IF;
 IF p_family='sales' THEN
  IF p_kind NOT IN ('invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision') THEN
   RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023';
  END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.sales_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND public.sales_command_access(x.actor_id,x.kind,x.target_id) IS TRUE;
  IF FOUND THEN p_payload:=public.sales_canonical_payload(p_payload); END IF;
 ELSE
  IF p_kind NOT IN ('proposal','decision') THEN RAISE EXCEPTION 'invalid command kind' USING ERRCODE='22023'; END IF;
  SELECT x.id,x.kind,x.target_id,x.payload,x.version,x.outcome,x.completed_at INTO j FROM public.overrun_command_journal x
  WHERE x.actor_id=p_actor AND x.command_key=p_key AND (
   (x.kind='proposal' AND (caps->>'operations')::boolean IS TRUE AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=x.target_id))
   OR (x.kind='decision' AND (caps->>'finance')::boolean IS TRUE AND EXISTS(
    SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
    WHERE o.id=x.target_id AND x.actor_id<>o.requested_by AND x.actor_id<>e.created_by)));
 END IF;
 IF NOT FOUND THEN
  RETURN jsonb_build_object('state','unresolved','commandId',NULL,'outcome',NULL,'executionAuthorized',false);
 END IF;
 IF j.kind IS DISTINCT FROM p_kind OR j.target_id IS DISTINCT FROM p_target OR j.payload IS DISTINCT FROM p_payload THEN
  RAISE EXCEPTION 'command evidence conflict' USING ERRCODE='40001';
 END IF;
 IF j.version=1 AND j.outcome IS NULL AND j.completed_at IS NULL THEN state:='prepared';
 ELSIF j.version=2 AND j.completed_at IS NOT NULL AND jsonb_typeof(j.outcome)='object' AND jsonb_typeof(j.outcome->'status')='string' THEN
  state:=CASE WHEN j.outcome->>'status'='abandoned' THEN 'abandoned' ELSE 'recorded' END;
 ELSE RAISE EXCEPTION 'invalid command outcome evidence' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('state',state,'commandId',j.id,'outcome',j.outcome,'executionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) TO shehnat_api_trade;
-- No direct journal/table grant. Existing execution functions and financial gates untouched.
COMMIT;
