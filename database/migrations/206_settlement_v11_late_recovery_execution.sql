BEGIN;
-- Provisional 165: independent, exact late-recovery approval and atomic
-- distribution of already verified incoming cash. Both gates default false.
-- No new receipt adapter, no change to 007, no runtime grants, no offsets.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable) VALUES
 ('finance.v11_late_recovery_approval_enabled','false','boolean','finance',false),
 ('finance.v11_late_recovery_execution_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_late_recovery_gate(p_key text) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key=p_key
 AND key IN ('finance.v11_late_recovery_approval_enabled','finance.v11_late_recovery_execution_enabled')),false)
$$;
REVOKE ALL ON FUNCTION public.v11_late_recovery_gate(text) FROM PUBLIC,shehnat_api_trade;

-- Resolve exact positive destinations against immutable account identity.
-- Aggregate repeated beneficiaries into the single ledger entry per account.
-- Only the trusted candidate calculation is used by the approval/executor.
CREATE FUNCTION public.v11_late_recovery_lines(p_calc jsonb,p_escrow uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE amt numeric; lines jsonb; total numeric; missing integer; n integer; positive numeric;
BEGIN
 IF jsonb_typeof(p_calc) IS DISTINCT FROM 'object'
 OR jsonb_typeof(p_calc->'allocations') IS DISTINCT FROM 'array'
 OR jsonb_typeof(p_calc->'shareholderBeneficiaries') IS DISTINCT FROM 'array'
 OR p_calc->>'fee' IS DISTINCT FROM '0' OR p_calc->>'managerShare' IS DISTINCT FROM '0'
 OR p_calc->'offsetApplied' IS DISTINCT FROM 'false'::jsonb
 OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=p_escrow AND kind='escrow')
 THEN RAISE EXCEPTION 'invalid recovery distribution input' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[p_calc->>'amount',p_calc->>'treasuryPayout',p_calc->>'shareholder',p_calc->>'reserve']) x
 WHERE x IS NULL OR x !~ '^(0|[1-9][0-9]{0,18})$' OR x::numeric>9223372036854775807)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'allocations') a
 WHERE a->>'amount' IS NULL OR a->>'amount' !~ '^(0|[1-9][0-9]{0,18})$'
 OR coalesce(a->>'source','') NOT IN ('investor','manager','treasury')
 OR (a->>'source'<>'treasury' AND a->>'partyId' IS NULL))
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') a
 WHERE a->>'amount' IS NULL OR a->>'amount' !~ '^[1-9][0-9]{0,18}$' OR a->>'partyId' IS NULL)
 THEN RAISE EXCEPTION 'invalid recovery amount encoding' USING ERRCODE='23514'; END IF;
 amt:=(p_calc->>'amount')::numeric;
 IF amt<=0 OR (SELECT coalesce(sum((a->>'amount')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a)<>amt
 OR (SELECT coalesce(sum((a->>'amount')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'='treasury')
 <> (p_calc->>'treasuryPayout')::numeric+(p_calc->>'shareholder')::numeric+(p_calc->>'reserve')::numeric
 OR (SELECT coalesce(sum((a->>'amount')::numeric),0) FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') a)<>(p_calc->>'shareholder')::numeric
 THEN RAISE EXCEPTION 'recovery allocation does not conserve cash' USING ERRCODE='23514'; END IF;
 WITH dest AS (
 SELECT 'wallet' kind,(a->>'partyId')::uuid party_id,(a->>'amount')::numeric amount
 FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'<>'treasury'
 UNION ALL SELECT 'wallet',(a->>'partyId')::uuid,(a->>'amount')::numeric FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') a
 UNION ALL SELECT 'treasury',NULL::uuid,(p_calc->>'treasuryPayout')::numeric
 UNION ALL SELECT 'reserve',NULL::uuid,(p_calc->>'reserve')::numeric
 ), resolved AS (
 SELECT a.id account_id,d.amount FROM dest d LEFT JOIN public.ledger_accounts a
 ON a.kind=d.kind AND a.party_id IS NOT DISTINCT FROM d.party_id WHERE d.amount>0
 ), grouped AS (
 SELECT account_id,sum(amount) amount FROM resolved GROUP BY account_id
 UNION ALL SELECT p_escrow,-amt
 )
 SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount::text) ORDER BY account_id),
 sum(amount),count(*) FILTER(WHERE account_id IS NULL),count(*),coalesce(sum(amount) FILTER(WHERE amount>0),0)
 INTO lines,total,missing,n,positive FROM grouped;
 IF missing<>0 OR n NOT BETWEEN 2 AND 10000 OR total<>0 OR positive<>amt
 THEN RAISE EXCEPTION 'missing recovery destination or unbalanced distribution' USING ERRCODE='23514'; END IF;
 RETURN lines;
END $$;
REVOKE ALL ON FUNCTION public.v11_late_recovery_lines(jsonb,uuid) FROM PUBLIC,shehnat_api_trade;

ALTER TABLE public.settlement_v11_late_recovery_candidates ADD CONSTRAINT uq_v11_recovery_candidate_hash UNIQUE(receipt_id,candidate_hash);
CREATE TABLE public.settlement_v11_late_recovery_approvals(
 receipt_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 lines_hash text NOT NULL CHECK(lines_hash ~ '^[0-9a-f]{64}$'),
 approved_by uuid NOT NULL REFERENCES public.users(id),
 classification_attested boolean NOT NULL,
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 approved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(receipt_id,candidate_hash) REFERENCES public.settlement_v11_late_recovery_candidates(receipt_id,candidate_hash),
 UNIQUE(receipt_id,candidate_hash,lines_hash)
);
CREATE TABLE public.settlement_v11_late_recovery_executions(
 receipt_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 lines_hash text NOT NULL,
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 executed_by uuid NOT NULL REFERENCES public.users(id),
 executed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(receipt_id,candidate_hash,lines_hash) REFERENCES public.settlement_v11_late_recovery_approvals(receipt_id,candidate_hash,lines_hash)
);
ALTER TABLE public.settlement_v11_late_recovery_approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_late_recovery_executions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_late_recovery_approvals,public.settlement_v11_late_recovery_executions FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_recovery_approval BEFORE UPDATE OR DELETE ON public.settlement_v11_late_recovery_approvals FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_approval_truncate BEFORE TRUNCATE ON public.settlement_v11_late_recovery_approvals FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_execution BEFORE UPDATE OR DELETE ON public.settlement_v11_late_recovery_executions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_execution_truncate BEFORE TRUNCATE ON public.settlement_v11_late_recovery_executions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Exact source revalidation under listing -> journal key -> ordered complete
-- account set locks. Reject any intervening escrow movement or other receipt
-- pending a broader cash-isolation design. This is a deliberately narrow
-- first-recovery adapter, not a cumulative settlement or expense adapter.
CREATE FUNCTION public.prepare_v11_late_recovery_execution(p_receipt uuid,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_late_recovery_candidates%ROWTYPE; s public.settlements%ROWTYPE;
 fresh jsonb; lines jsonb; escrow uuid; original_at timestamptz; cash numeric; floor_cents numeric;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=p_receipt;
 IF c.candidate_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'recovery candidate mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT s FROM public.settlements WHERE id=c.settlement_id;
 PERFORM public.lock_v11_recovery_receipt_sources(s.id);
 IF NOT pg_try_advisory_xact_lock(hashtextextended('settlement-late-recovery:'||p_receipt::text,0)) THEN
  RAISE EXCEPTION 'recovery journal key busy' USING ERRCODE='55P03';
 END IF;
 escrow:=(c.candidate#>>'{receipt,escrowAccountId}')::uuid;
 lines:=public.v11_late_recovery_lines(c.candidate->'calculation',escrow);
 PERFORM a.id FROM public.ledger_accounts a WHERE EXISTS(SELECT 1 FROM jsonb_array_elements(lines) x WHERE a.id=(x->>'account_id')::uuid)
 OR EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.account_id=a.id AND e.transaction_id IN
 (s.ledger_transaction_id,(c.candidate#>>'{receipt,journalId}')::uuid))
 ORDER BY a.id FOR UPDATE OF a NOWAIT;
 fresh:=public.build_v11_late_recovery(s.id,p_receipt,(c.candidate#>>'{classification,assertedPrincipalCents}')::bigint,
 (c.candidate#>>'{classification,assertedProfitCents}')::bigint,(c.candidate#>>'{classification,documentVersionId}')::uuid);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM p_hash
 THEN RAISE EXCEPTION 'recovery source changed' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_parties lp WHERE lp.listing_version_id=s.listing_version_id AND lp.is_shareholder)
 AND NOT EXISTS(SELECT 1 FROM public.listing_shareholder_approvals sh WHERE sh.listing_version_id=s.listing_version_id)
 THEN RAISE EXCEPTION 'pinned shareholder approval required' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u WHERE u.receipt_id=p_receipt AND u.status IN ('proposed','approved','consumed'))
 THEN RAISE EXCEPTION 'recovery receipt has other utilization' USING ERRCODE='23514'; END IF;
 SELECT posted_at INTO STRICT original_at FROM public.ledger_transactions WHERE id=s.ledger_transaction_id;
 IF EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id
 WHERE e.account_id=escrow AND t.status='posted' AND t.posted_at>=original_at
 AND t.id<>s.ledger_transaction_id AND t.id<>(fresh#>>'{receipt,journalId}')::uuid)
 THEN RAISE EXCEPTION 'intervening escrow movements require reconciliation' USING ERRCODE='23514'; END IF;
 SELECT balance_cents INTO STRICT cash FROM public.ledger_balances WHERE account_id=escrow;
 floor_cents:=public.listing_retention_remaining(escrow);
 IF cash<>floor_cents+(fresh#>>'{receipt,amountCents}')::numeric
 THEN RAISE EXCEPTION 'recovery cash not isolated from protected escrow' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('lines',lines,'linesHash',encode(sha256(convert_to(lines::text,'UTF8')),'hex'),
 'classificationAttestationRequired',jsonb_typeof(fresh->'classification')='object');
END $$;
REVOKE ALL ON FUNCTION public.prepare_v11_late_recovery_execution(uuid,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_v11_late_recovery_approval() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_late_recovery_candidates%ROWTYPE; plan jsonb;
BEGIN
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_approval_enabled')
 THEN RAISE EXCEPTION 'late recovery approval disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.treasury_require_permission(NEW.approved_by);
 SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=NEW.receipt_id;
 IF c.maker_id=NEW.approved_by THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 plan:=public.prepare_v11_late_recovery_execution(NEW.receipt_id,NEW.candidate_hash);
 PERFORM public.treasury_require_permission(NEW.approved_by);
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_approval_enabled') THEN RAISE EXCEPTION 'late recovery approval disabled' USING ERRCODE='55000'; END IF;
 IF NEW.lines_hash IS DISTINCT FROM plan->>'linesHash'
 OR NEW.classification_attested IS DISTINCT FROM (plan->>'classificationAttestationRequired')::boolean
 THEN RAISE EXCEPTION 'exact recovery financial approval required' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_late_recovery_approval() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_recovery_approval BEFORE INSERT ON public.settlement_v11_late_recovery_approvals FOR EACH ROW EXECUTE FUNCTION public.guard_v11_late_recovery_approval();

CREATE FUNCTION public.approve_v11_late_recovery(p_actor uuid,p_receipt uuid,p_hash text,p_attest_classification boolean,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_late_recovery_candidates%ROWTYPE; a public.settlement_v11_late_recovery_approvals%ROWTYPE; plan jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_receipt IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_attest_classification IS NULL
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid recovery approval' USING ERRCODE='22023'; END IF;
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_approval_enabled')
 THEN RAISE EXCEPTION 'late recovery approval disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=p_receipt;
 IF c.maker_id=p_actor THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 PERFORM public.lock_v11_recovery_receipt_sources(c.settlement_id);
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_approval_enabled') THEN RAISE EXCEPTION 'late recovery approval disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO a FROM public.settlement_v11_late_recovery_approvals WHERE receipt_id=p_receipt;
 IF FOUND THEN
  IF a.candidate_hash<>p_hash OR a.approved_by<>p_actor OR a.classification_attested<>p_attest_classification OR a.reason<>btrim(p_reason)
  THEN RAISE EXCEPTION 'recovery approval conflict' USING ERRCODE='40001'; END IF;
 ELSE
  plan:=public.prepare_v11_late_recovery_execution(p_receipt,p_hash);
  INSERT INTO public.settlement_v11_late_recovery_approvals(receipt_id,candidate_hash,lines_hash,approved_by,classification_attested,reason)
  VALUES(p_receipt,p_hash,plan->>'linesHash',p_actor,p_attest_classification,btrim(p_reason)) RETURNING * INTO a;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.late_recovery.approve','settlement',c.settlement_id,
   jsonb_build_object('receiptId',p_receipt,'candidateHash',p_hash,'linesHash',a.lines_hash,'classificationAttested',a.classification_attested));
 END IF;
 RETURN jsonb_build_object('receiptId',p_receipt,'candidateHash',p_hash,'linesHash',a.lines_hash,
 'decision','approve_late_recovery','classificationAttested',a.classification_attested,'approvedAt',a.approved_at,
 'financialApproval',true,'executionRecorded',false,'postingAuthorizedByThisReceiptAlone',false);
END $$;
REVOKE ALL ON FUNCTION public.approve_v11_late_recovery(uuid,uuid,text,boolean,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_v11_late_recovery_execution() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_late_recovery_candidates%ROWTYPE; a public.settlement_v11_late_recovery_approvals%ROWTYPE; t public.ledger_transactions%ROWTYPE; lines jsonb;
BEGIN
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_execution_enabled') OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'late recovery execution disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.treasury_require_permission(NEW.executed_by);
 SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=NEW.receipt_id;
 SELECT * INTO STRICT a FROM public.settlement_v11_late_recovery_approvals WHERE receipt_id=NEW.receipt_id;
 IF c.maker_id=NEW.executed_by OR c.maker_id=a.approved_by THEN RAISE EXCEPTION 'independent recovery approval required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(a.approved_by);
 SELECT * INTO STRICT t FROM public.ledger_transactions WHERE id=NEW.journal_id;
 SELECT jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id)
 INTO lines FROM public.ledger_entries e WHERE e.transaction_id=t.id;
 IF NEW.candidate_hash<>a.candidate_hash OR NEW.lines_hash<>a.lines_hash
 OR t.status<>'posted' OR t.kind<>'settlement_late_recovery' OR t.created_by IS DISTINCT FROM NEW.executed_by
 OR t.reference IS DISTINCT FROM NEW.receipt_id::text OR t.idempotency_key<>'settlement-late-recovery:'||NEW.receipt_id::text
 OR t.reverses_transaction_id IS NOT NULL OR encode(sha256(convert_to(lines::text,'UTF8')),'hex') IS DISTINCT FROM a.lines_hash
 THEN RAISE EXCEPTION 'recovery execution journal mismatch' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_late_recovery_execution() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_recovery_execution BEFORE INSERT ON public.settlement_v11_late_recovery_executions FOR EACH ROW EXECUTE FUNCTION public.guard_v11_late_recovery_execution();

CREATE FUNCTION public.execute_v11_late_recovery(p_actor uuid,p_receipt uuid,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_late_recovery_candidates%ROWTYPE; a public.settlement_v11_late_recovery_approvals%ROWTYPE;
 x public.settlement_v11_late_recovery_executions%ROWTYPE; plan jsonb; j uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF p_receipt IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid recovery execution' USING ERRCODE='22023'; END IF;
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_execution_enabled') OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'late recovery execution disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=p_receipt;
 PERFORM public.lock_v11_recovery_receipt_sources(c.settlement_id);
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_execution_enabled') OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'late recovery execution disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT a FROM public.settlement_v11_late_recovery_approvals WHERE receipt_id=p_receipt;
 IF c.maker_id=p_actor OR c.maker_id=a.approved_by THEN RAISE EXCEPTION 'independent recovery approval required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(a.approved_by);
 IF a.candidate_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'recovery approval mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.settlement_v11_late_recovery_executions WHERE receipt_id=p_receipt;
 IF FOUND THEN
  -- Durable replay validates immutable journal linkage without requiring unspent escrow.
  IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions j WHERE j.id=x.journal_id AND j.status='posted' AND j.kind='settlement_late_recovery' AND j.created_by=x.executed_by) OR x.candidate_hash IS DISTINCT FROM a.candidate_hash OR x.lines_hash IS DISTINCT FROM a.lines_hash THEN RAISE EXCEPTION 'recovery execution record mismatch' USING ERRCODE='23514'; END IF;
  IF x.executed_by<>p_actor THEN RAISE EXCEPTION 'recovery execution actor mismatch' USING ERRCODE='40001'; END IF;
 ELSE
  plan:=public.prepare_v11_late_recovery_execution(p_receipt,p_hash);
  IF plan->>'linesHash' IS DISTINCT FROM a.lines_hash OR (plan->>'classificationAttestationRequired')::boolean IS DISTINCT FROM a.classification_attested
  THEN RAISE EXCEPTION 'recovery approval stale' USING ERRCODE='40001'; END IF;
  PERFORM public.treasury_require_permission(p_actor);
  PERFORM public.treasury_require_permission(a.approved_by);
  IF NOT public.v11_late_recovery_gate('finance.v11_late_recovery_execution_enabled') OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'late recovery execution disabled' USING ERRCODE='55000'; END IF;
  j:=public.ledger_post('settlement_late_recovery','settlement-late-recovery:'||p_receipt::text,plan->'lines',p_receipt::text,NULL,p_actor);
  INSERT INTO public.settlement_v11_late_recovery_executions(receipt_id,candidate_hash,lines_hash,journal_id,executed_by)
  VALUES(p_receipt,p_hash,a.lines_hash,j,p_actor) RETURNING * INTO x;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.late_recovery.execute','settlement',c.settlement_id,
   jsonb_build_object('receiptId',p_receipt,'candidateHash',p_hash,'journalId',j));
 END IF;
 RETURN jsonb_build_object('receiptId',p_receipt,'candidateHash',p_hash,'journalId',x.journal_id,
 'executedAt',x.executed_at,'executionRecorded',true,'offsetApplied',false);
END $$;
REVOKE ALL ON FUNCTION public.execute_v11_late_recovery(uuid,uuid,text) FROM PUBLIC,shehnat_api_trade;
COMMIT;
