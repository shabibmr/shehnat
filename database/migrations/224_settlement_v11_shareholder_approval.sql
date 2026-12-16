BEGIN;
-- B01 reserved 221 (register 4eb5fb4e). Main already has 221_withdrawal_cancellation_and_audit.sql,
-- so this file is 224. Dedicated, immutable, independent shareholder settlement approval
-- with a verified owner documentary exception. Dependency order 201, 208, 217, 224.
-- No posting, journal, source freeze, ledger change, runtime grant or financial activation.
-- All functions are SECURITY INVOKER (operator-only). Gate default off, not editable.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_shareholder_settlement_approval_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_shareholder_settlement_approval_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_shareholder_settlement_approval_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_shareholder_settlement_approval_enabled() FROM PUBLIC,shehnat_api_trade;

-- Exact-cent USD destination plan for a shareholder settlement. Reuses the 208 shape and
-- adds shareholder and Reserve lines. Beneficiary pinning is checked by the caller.
CREATE FUNCTION public.v11_shareholder_settlement_distribution_plan(p_calc jsonb,p_manager uuid,p_escrow uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE distributions jsonb; lines jsonb; total numeric; distributable numeric; missing integer; n integer;
 share numeric; reserve numeric; profit numeric; treasury_payout numeric;
BEGIN
 IF jsonb_typeof(p_calc) IS DISTINCT FROM 'object' OR jsonb_typeof(p_calc->'allocations') IS DISTINCT FROM 'array'
 OR jsonb_array_length(p_calc->'allocations') NOT BETWEEN 1 AND 5000
 OR jsonb_typeof(p_calc->'shareholderBeneficiaries') IS DISTINCT FROM 'array' OR jsonb_array_length(p_calc->'shareholderBeneficiaries')>2
 OR coalesce(p_calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
 OR p_manager IS NULL OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=p_escrow AND kind='escrow' AND currency_code='USD')
 THEN RAISE EXCEPTION 'unsupported shareholder distribution plan' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[p_calc->>'distributable',p_calc->>'fee',p_calc->>'manager',p_calc->>'treasuryPayout',p_calc->>'participantPayout',p_calc->>'shareholder',p_calc->>'reserve']) x
 WHERE x IS NULL OR x !~ '^(0|[1-9][0-9]{0,18})$' OR x::numeric>9223372036854775807)
 OR p_calc->>'treasuryProfit' IS NULL OR p_calc->>'treasuryProfit' !~ '^-?(0|[1-9][0-9]{0,18})$'
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'allocations') a
 WHERE coalesce(a->>'source','') NOT IN ('investor','manager','treasury') OR a->>'id' IS NULL OR a->>'payout' IS NULL
 OR a->>'payout' !~ '^(0|[1-9][0-9]{0,18})$' OR (a->>'payout')::numeric>9223372036854775807
 OR (a->>'source'<>'treasury' AND a->>'partyId' IS NULL) OR (a->>'source'='treasury' AND a->>'partyId' IS NOT NULL)
 OR (a->>'source'='manager' AND a->>'partyId' IS DISTINCT FROM p_manager::text))
 OR (SELECT count(DISTINCT a->>'id') FROM jsonb_array_elements(p_calc->'allocations') a)<>jsonb_array_length(p_calc->'allocations')
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') b
 WHERE jsonb_typeof(b) IS DISTINCT FROM 'object' OR coalesce(b->>'partyId','') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
 OR coalesce(b->>'amount','') !~ '^[1-9][0-9]{0,18}$' OR (b->>'amount')::numeric>9223372036854775807)
 OR (SELECT count(DISTINCT b->>'partyId') FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') b)<>jsonb_array_length(p_calc->'shareholderBeneficiaries')
 THEN RAISE EXCEPTION 'invalid shareholder distribution inputs' USING ERRCODE='23514'; END IF;
 distributable:=(p_calc->>'distributable')::numeric; share:=(p_calc->>'shareholder')::numeric;
 reserve:=(p_calc->>'reserve')::numeric; profit:=(p_calc->>'treasuryProfit')::numeric; treasury_payout:=(p_calc->>'treasuryPayout')::numeric;
 IF (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'='treasury')<>treasury_payout+share+reserve
 OR (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'<>'treasury')<>(p_calc->>'participantPayout')::numeric
 OR (SELECT coalesce(sum((b->>'amount')::numeric),0) FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') b)<>share
 OR (p_calc->>'participantPayout')::numeric+treasury_payout+(p_calc->>'manager')::numeric+(p_calc->>'fee')::numeric+share+reserve<>distributable
 OR (CASE WHEN profit>0 THEN share+reserve<>profit ELSE share<>0 OR reserve<>0 END)
 OR p_calc->'zeroDistribution' IS DISTINCT FROM to_jsonb(distributable=0)
 OR p_calc->'monetaryJournalRequired' IS DISTINCT FROM to_jsonb(distributable<>0)
 THEN RAISE EXCEPTION 'shareholder distribution conservation failure' USING ERRCODE='23514'; END IF;
 WITH dest AS (
 SELECT 'capital_and_result' distribution_kind,(a->>'id')::uuid contribution_id,(a->>'partyId')::uuid party_id,'wallet' account_kind,(a->>'payout')::numeric amount
 FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'<>'treasury'
 UNION ALL SELECT 'treasury_capital_and_result',NULL::uuid,NULL::uuid,'treasury',treasury_payout
 UNION ALL SELECT 'shareholder_share',NULL::uuid,(b->>'partyId')::uuid,'wallet',(b->>'amount')::numeric
 FROM jsonb_array_elements(p_calc->'shareholderBeneficiaries') b
 UNION ALL SELECT 'reserve_share',NULL::uuid,NULL::uuid,'reserve',reserve
 UNION ALL SELECT 'manager_share',NULL::uuid,p_manager,'wallet',(p_calc->>'manager')::numeric
 UNION ALL SELECT 'service_fee',NULL::uuid,NULL::uuid,'revenue',(p_calc->>'fee')::numeric
 ), resolved AS (
 SELECT d.*,a.id account_id FROM dest d LEFT JOIN public.ledger_accounts a
 ON a.kind=d.account_kind AND a.party_id IS NOT DISTINCT FROM d.party_id AND a.listing_id IS NULL AND a.currency_code='USD' WHERE d.amount>0
 ) SELECT coalesce(jsonb_agg(jsonb_build_object('kind',distribution_kind,'contributionId',contribution_id,'partyId',party_id,
 'accountId',account_id,'amountCents',amount::bigint::text) ORDER BY distribution_kind,contribution_id,party_id,account_id),'[]'::jsonb),
 coalesce(sum(amount),0),count(*) FILTER(WHERE account_id IS NULL),count(*)
 INTO distributions,total,missing,n FROM resolved;
 IF missing<>0 OR total<>distributable OR (distributable>0 AND n<1)
 THEN RAISE EXCEPTION 'missing destination or unbalanced shareholder settlement' USING ERRCODE='23514'; END IF;
 IF distributable=0 THEN lines:='[]'::jsonb;
 ELSE
  SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount::text) ORDER BY account_id) INTO lines
  FROM (SELECT (d->>'accountId')::uuid account_id,sum((d->>'amountCents')::bigint) amount
  FROM jsonb_array_elements(distributions) d GROUP BY 1 UNION ALL SELECT p_escrow,-distributable) q;
  IF jsonb_array_length(lines) NOT BETWEEN 2 AND 10000 THEN RAISE EXCEPTION 'settlement journal capacity'; END IF;
 END IF;
 RETURN jsonb_build_object('distributions',distributions,'journalLines',lines,'distributableCents',distributable::text,
 'zeroDistribution',distributable=0,'monetaryJournalRequired',distributable<>0,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.v11_shareholder_settlement_distribution_plan(jsonb,uuid,uuid) FROM PUBLIC,shehnat_api_trade;

-- Fixed typed encoding (positional JSON array) bound into every exception. The caller never supplies it.
CREATE FUNCTION public.v11_shareholder_exception_digest(p_diagnostic uuid,p_listing uuid,p_version uuid,p_candidate text,p_source text,
 p_blocker text,p_signer uuid,p_text text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT encode(sha256(convert_to(jsonb_build_array('shehnat.v11.shareholder_exception.v1',p_diagnostic,p_listing,p_version,
 p_candidate,p_source,p_blocker,p_signer,p_text)::text,'UTF8')),'hex')
$$;
REVOKE ALL ON FUNCTION public.v11_shareholder_exception_digest(uuid,uuid,uuid,text,text,text,uuid,text) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_shareholder_exceptions(
 diagnostic_id uuid PRIMARY KEY,
 listing_id uuid NOT NULL,
 listing_version_id uuid NOT NULL,
 candidate_hash text NOT NULL CHECK(candidate_hash ~ '^[0-9a-f]{64}$'),
 source_digest text NOT NULL CHECK(source_digest ~ '^[0-9a-f]{64}$'),
 blocker_code text NOT NULL CHECK(blocker_code='related_party_and_sharia_documentary_verification_pending'),
 exception_text text NOT NULL CHECK(length(btrim(exception_text)) BETWEEN 1 AND 2000 AND length(exception_text)<=2000),
 signed_by uuid NOT NULL REFERENCES public.users(id),
 -- Database time the typed confirmation was recorded. Not authentication time, typing time or a cryptographic signing time.
 signed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 exception_digest text NOT NULL CHECK(exception_digest ~ '^[0-9a-f]{64}$'),
 UNIQUE(diagnostic_id,exception_digest),
 FOREIGN KEY(diagnostic_id,candidate_hash) REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id,candidate_hash),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 CHECK(exception_digest=public.v11_shareholder_exception_digest(diagnostic_id,listing_id,listing_version_id,candidate_hash,source_digest,blocker_code,signed_by,exception_text))
);
ALTER TABLE public.settlement_v11_shareholder_exceptions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_shareholder_exceptions FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_shareholder_exception BEFORE UPDATE OR DELETE ON public.settlement_v11_shareholder_exceptions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_shareholder_exception_truncate BEFORE TRUNCATE ON public.settlement_v11_shareholder_exceptions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Conflicting row locks on the signer user, qualifying membership and owner role, in that order, then a
-- recheck of the canonical owner predicate. NOWAIT aborts when suspension or revocation holds a lock;
-- the caller must start a fresh authorized transaction. Locks are held to commit.
CREATE FUNCTION public.v11_lock_current_owner(p_user uuid) RETURNS boolean
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_user IS NULL THEN RETURN false; END IF;
 PERFORM 1 FROM public.users WHERE id=p_user FOR SHARE NOWAIT;
 PERFORM 1 FROM public.user_roles WHERE user_id=p_user ORDER BY id FOR SHARE NOWAIT;
 PERFORM 1 FROM public.roles ro JOIN public.user_roles ur ON ur.role_id=ro.id WHERE ur.user_id=p_user ORDER BY ro.id FOR SHARE OF ro NOWAIT;
 RETURN public.common_is_owner(p_user);
END $$;
REVOKE ALL ON FUNCTION public.v11_lock_current_owner(uuid) FROM PUBLIC,shehnat_api_trade;

-- Protected insert: every path (sign function or direct operator insert) is re-derived from authoritative
-- records. Mismatching caller values are refused; the stored time is always the database time. The audit
-- event is written by an AFTER INSERT trigger so row and event commit or roll back together.
CREATE FUNCTION public.guard_v11_shareholder_exception() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE; src jsonb;
BEGIN
 IF NOT public.v11_shareholder_settlement_approval_enabled() THEN RAISE EXCEPTION 'shareholder settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent shareholder exception transaction required' USING ERRCODE='25001'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=NEW.diagnostic_id;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 IF NOT public.v11_lock_current_owner(NEW.signed_by) THEN RAISE EXCEPTION 'current owner required' USING ERRCODE='42501'; END IF;
 IF NEW.listing_id IS DISTINCT FROM d.listing_id OR NEW.listing_version_id IS DISTINCT FROM d.listing_version_id
 THEN RAISE EXCEPTION 'shareholder exception listing mismatch' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 IF x.candidate_hash IS DISTINCT FROM NEW.candidate_hash THEN RAISE EXCEPTION 'shareholder exception candidate mismatch' USING ERRCODE='40001'; END IF;
 src:=public.v11_shareholder_settlement_source(d.id);
 IF src->>'sourceDigest' IS DISTINCT FROM NEW.source_digest OR src->>'candidateHash' IS DISTINCT FROM NEW.candidate_hash
 THEN RAISE EXCEPTION 'stale shareholder exception source' USING ERRCODE='40001'; END IF;
 IF NOT (x.candidate->'blockers' ? NEW.blocker_code) THEN RAISE EXCEPTION 'blocker not present on candidate' USING ERRCODE='23514'; END IF;
 NEW.signed_at:=clock_timestamp();
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_shareholder_exception() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER a_guard_v11_shareholder_exception BEFORE INSERT ON public.settlement_v11_shareholder_exceptions
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_shareholder_exception();

CREATE FUNCTION public.audit_v11_shareholder_exception() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(NEW.signed_by,'user','settlement.v11.shareholder_documentary_exception_recorded','listing',NEW.listing_id,
 jsonb_build_object('exceptionId',NEW.diagnostic_id,'diagnosticId',NEW.diagnostic_id,'listingVersionId',NEW.listing_version_id,
 'candidateHash',NEW.candidate_hash,'sourceDigest',NEW.source_digest,'exceptionDigest',NEW.exception_digest,
 'blockerCode',NEW.blocker_code,'signedBy',NEW.signed_by,'signedAt',NEW.signed_at));
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.audit_v11_shareholder_exception() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER z_audit_v11_shareholder_exception AFTER INSERT ON public.settlement_v11_shareholder_exceptions
 FOR EACH ROW EXECUTE FUNCTION public.audit_v11_shareholder_exception();

CREATE FUNCTION public.sign_v11_shareholder_documentary_exception(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_source_digest text,
 p_blocker text,p_text text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE;
 ex public.settlement_v11_shareholder_exceptions%ROWTYPE; replayed boolean:=false;
BEGIN
 IF NOT public.v11_shareholder_settlement_approval_enabled() THEN RAISE EXCEPTION 'shareholder settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent shareholder exception transaction required' USING ERRCODE='25001'; END IF;
 IF p_actor IS NULL OR p_diagnostic IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$'
 OR p_source_digest IS NULL OR p_source_digest !~ '^[0-9a-f]{64}$' OR p_blocker IS DISTINCT FROM 'related_party_and_sharia_documentary_verification_pending'
 OR p_text IS NULL OR length(btrim(p_text)) NOT BETWEEN 1 AND 2000 OR length(p_text)>2000
 THEN RAISE EXCEPTION 'invalid shareholder documentary exception' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 IF NOT public.v11_lock_current_owner(p_actor) THEN RAISE EXCEPTION 'current owner required' USING ERRCODE='42501'; END IF;
 SELECT * INTO ex FROM public.settlement_v11_shareholder_exceptions WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF ex.signed_by<>p_actor OR ex.candidate_hash<>p_candidate_hash OR ex.source_digest<>p_source_digest
  OR ex.blocker_code<>p_blocker OR ex.exception_text<>p_text
  THEN RAISE EXCEPTION 'shareholder documentary exception conflict' USING ERRCODE='40001'; END IF;
  replayed:=true;
 ELSE
  -- The guard trigger re-derives listing, version, candidate, source and signer and records the database
  -- time; the AFTER INSERT trigger writes the recorded audit event in the same transaction.
  INSERT INTO public.settlement_v11_shareholder_exceptions(diagnostic_id,listing_id,listing_version_id,candidate_hash,source_digest,
   blocker_code,exception_text,signed_by,exception_digest)
  VALUES(d.id,d.listing_id,d.listing_version_id,p_candidate_hash,p_source_digest,p_blocker,p_text,p_actor,
   public.v11_shareholder_exception_digest(d.id,d.listing_id,d.listing_version_id,p_candidate_hash,p_source_digest,p_blocker,p_actor,p_text))
  RETURNING * INTO ex;
 END IF;
 RETURN jsonb_build_object('exceptionId',ex.diagnostic_id,'diagnosticId',ex.diagnostic_id,'exceptionDigest',ex.exception_digest,'signedBy',ex.signed_by,'signedAt',ex.signed_at,
 'blockerCode',ex.blocker_code,'candidateHash',ex.candidate_hash,'sourceDigest',ex.source_digest,'replayed',replayed,
 'financialApproval',false,'postingAuthorized',false,'executionEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.sign_v11_shareholder_documentary_exception(uuid,uuid,text,text,text,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.prepare_v11_shareholder_settlement_decision(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_source_digest text,
 p_decision text,p_exception_digest text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 l public.listings%ROWTYPE; ex public.settlement_v11_shareholder_exceptions%ROWTYPE;
 fresh jsonb; calc jsonb; src jsonb; plan jsonb; recon jsonb; reviewer uuid; prep_reviewer uuid; owner_exception jsonb:='null'::jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent financial approval transaction required' USING ERRCODE='25001'; END IF;
 IF NOT public.v11_shareholder_settlement_approval_enabled() THEN RAISE EXCEPTION 'shareholder settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF p_diagnostic IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_source_digest IS NULL OR p_source_digest !~ '^[0-9a-f]{64}$'
 OR p_decision IS NULL OR p_decision NOT IN ('approve_settlement','return_for_correction')
 OR (p_decision='approve_settlement' AND (p_exception_digest IS NULL OR p_exception_digest !~ '^[0-9a-f]{64}$'))
 OR (p_decision='return_for_correction' AND p_exception_digest IS NOT NULL)
 THEN RAISE EXCEPTION 'invalid shareholder settlement decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT l FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 SELECT reviewer_id INTO reviewer FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id AND candidate_hash=p_candidate_hash AND disposition='calculation_checked';
 SELECT reviewed_by INTO prep_reviewer FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=d.id AND evidence_hash=p.evidence_hash AND disposition='examined';
 IF x.maker_id=p_actor OR d.captured_by=p_actor OR x.maker_id<>d.captured_by OR p_actor IN(reviewer,prep_reviewer)
 THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 IF x.candidate_hash IS DISTINCT FROM p_candidate_hash THEN RAISE EXCEPTION 'financial approval candidate mismatch' USING ERRCODE='40001'; END IF;
 fresh:=public.build_settlement_v11_candidate(d.id);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM p_candidate_hash
 THEN RAISE EXCEPTION 'stale financial approval candidate' USING ERRCODE='40001'; END IF;
 src:=public.v11_shareholder_settlement_source(d.id);
 IF src->>'sourceDigest' IS DISTINCT FROM p_source_digest OR src->>'candidateHash' IS DISTINCT FROM p_candidate_hash
 THEN RAISE EXCEPTION 'stale shareholder approval source' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=d.id)
 THEN RAISE EXCEPTION 'diagnostic already decided on the general path' USING ERRCODE='23514'; END IF;
 PERFORM public.assert_v11_settlement_approval_source(l.id,d.listing_version_id,p.evidence->'snapshot');
 calc:=fresh->'calculation';
 IF p_decision='approve_settlement' THEN
  IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
   WHERE v.id=l.approved_version_id AND r.id=x.financial_rule_version_id AND r.status='approved'
   AND r.calculation_version='SHEHNAT-FBR-001-v1.1' AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1'
   AND r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp()))
  THEN RAISE EXCEPTION 'approved pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
  IF reviewer IS NULL OR prep_reviewer IS NULL OR reviewer=x.maker_id OR prep_reviewer=x.maker_id
  THEN RAISE EXCEPTION 'independent source and calculation reviews required' USING ERRCODE='42501'; END IF;
  PERFORM public.treasury_require_permission(reviewer);PERFORM public.treasury_require_permission(prep_reviewer);
  -- The only accepted preparation blocker is the shareholder policy item, which the validated 217 source
  -- resolves. The documentary blocker is candidate-level and covered by the signed owner exception only.
  -- Any other blocker, outstanding expense, shortfall or exceptional loss stays outside this approval.
  IF l.status<>'live' OR p.evidence->'blockers' IS DISTINCT FROM '["shareholder_policy_unresolved"]'::jsonb
  OR (e.evidence->>'pendingExpenseCount')::integer<>0 OR (e.evidence->>'invalidEvidenceCount')::integer<>0
  OR e.evidence->>'unpaidCostCents' IS DISTINCT FROM '0'
  OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'true'::jsonb
  OR coalesce(calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
  OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id)
  THEN RAISE EXCEPTION 'shareholder settlement approval requires a resolved source; other cases pending' USING ERRCODE='23514'; END IF;
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(calc->'shareholderBeneficiaries') b
   WHERE b->>'partyId' IS DISTINCT FROM x.candidate->>'buyerPartyId' AND b->>'partyId' IS DISTINCT FROM x.candidate->>'managerShareholderPartyId')
  THEN RAISE EXCEPTION 'shareholder beneficiary is not a pinned party' USING ERRCODE='23514'; END IF;
  SELECT * INTO ex FROM public.settlement_v11_shareholder_exceptions WHERE diagnostic_id=d.id;
  IF NOT FOUND OR ex.exception_digest IS DISTINCT FROM p_exception_digest OR ex.candidate_hash<>p_candidate_hash OR ex.source_digest<>p_source_digest
  OR ex.listing_id<>l.id OR ex.listing_version_id<>d.listing_version_id OR ex.blocker_code<>'related_party_and_sharia_documentary_verification_pending'
  OR NOT (x.candidate->'blockers' ? ex.blocker_code)
  OR ex.exception_digest<>public.v11_shareholder_exception_digest(d.id,l.id,d.listing_version_id,p_candidate_hash,p_source_digest,ex.blocker_code,ex.signed_by,ex.exception_text)
  THEN RAISE EXCEPTION 'valid current owner documentary exception required' USING ERRCODE='23514'; END IF;
  owner_exception:=jsonb_build_object('exceptionDigest',ex.exception_digest,'signedBy',ex.signed_by,'signedAt',ex.signed_at,'blockerCode',ex.blocker_code);
  recon:=public.sale_listing_reconciliation(p_actor,l.id);
  IF recon->'preconditionsSatisfied' IS DISTINCT FROM 'true'::jsonb OR recon->>'reconciliationStatus' IS DISTINCT FROM 'matched'
  OR recon->>'capitalCents' IS DISTINCT FROM calc->>'capital' OR recon->>'actualEscrowCents' IS DISTINCT FROM calc->>'escrow'
  THEN RAISE EXCEPTION 'settlement approval reconciliation failed' USING ERRCODE='23514'; END IF;
  PERFORM public.v11_legacy_recovery_receipt_source((a->>'id')::uuid) FROM jsonb_array_elements(p.evidence#>'{snapshot,receipts}') a;
  plan:=public.v11_shareholder_settlement_distribution_plan(calc,l.manager_party_id,(e.evidence->>'escrowAccountId')::uuid);
 ELSE
  plan:=jsonb_build_object('distributions','[]'::jsonb,'journalLines','[]'::jsonb,'postingAuthorized',false);
 END IF;
 RETURN plan||jsonb_build_object('settlementScope','shareholder_treasury_profit','diagnosticId',d.id,'candidateHash',x.candidate_hash,
 'listingId',l.id,'listingVersionId',d.listing_version_id,'sourceHash',p.source_hash,'sourceDigest',p_source_digest,
 'preparationHash',p.evidence_hash,'liabilityHash',e.evidence_hash,'financialRuleVersionId',x.financial_rule_version_id,
 'termsHash',x.candidate->>'termsHash','ruleParametersHash',x.candidate->>'ruleParametersHash',
 'buyerPartyId',x.candidate->'buyerPartyId','managerShareholderPartyId',x.candidate->'managerShareholderPartyId',
 'shareholderShareBps',x.candidate->'shareholderShareBps','approvedBy',p_actor,'sourceReviewerId',prep_reviewer,'calculationReviewerId',reviewer,
 'ownerException',owner_exception,'decision',p_decision,'financialApproval',p_decision='approve_settlement',
 'sourceFrozen',false,'postingAuthorized',false,'executionEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.prepare_v11_shareholder_settlement_decision(uuid,uuid,text,text,text,text) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_shareholder_decisions(
 diagnostic_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 source_digest text NOT NULL CHECK(source_digest ~ '^[0-9a-f]{64}$'),
 exception_digest text CHECK(exception_digest ~ '^[0-9a-f]{64}$'),
 decided_by uuid NOT NULL REFERENCES public.users(id),
 decision text NOT NULL CHECK(decision IN ('approve_settlement','return_for_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 plan jsonb NOT NULL CHECK(jsonb_typeof(plan)='object'),
 plan_hash text NOT NULL CHECK(plan_hash=encode(sha256(convert_to(plan::text,'UTF8')),'hex')),
 decided_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,candidate_hash) REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id,candidate_hash),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 FOREIGN KEY(diagnostic_id,exception_digest) REFERENCES public.settlement_v11_shareholder_exceptions(diagnostic_id,exception_digest),
 CHECK((decision='approve_settlement')=(exception_digest IS NOT NULL)),
 CHECK(plan->>'settlementScope'='shareholder_treasury_profit'),
 CHECK(plan->>'diagnosticId' IS NOT DISTINCT FROM diagnostic_id::text),
 CHECK(plan->>'candidateHash' IS NOT DISTINCT FROM candidate_hash),
 CHECK(plan->>'sourceDigest' IS NOT DISTINCT FROM source_digest),
 CHECK(plan->>'listingId' IS NOT DISTINCT FROM listing_id::text),
 CHECK(plan->>'listingVersionId' IS NOT DISTINCT FROM listing_version_id::text),
 CHECK(plan->>'decision' IS NOT DISTINCT FROM decision),
 CHECK(plan->>'approvedBy' IS NOT DISTINCT FROM decided_by::text),
 CHECK(plan->'financialApproval' IS NOT DISTINCT FROM to_jsonb(decision='approve_settlement')),
 CHECK(plan->'postingAuthorized' IS NOT DISTINCT FROM 'false'::jsonb AND plan->'sourceFrozen' IS NOT DISTINCT FROM 'false'::jsonb)
);
ALTER TABLE public.settlement_v11_shareholder_decisions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_shareholder_decisions FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_shareholder_decision BEFORE UPDATE OR DELETE ON public.settlement_v11_shareholder_decisions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_shareholder_decision_truncate BEFORE TRUNCATE ON public.settlement_v11_shareholder_decisions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.guard_v11_shareholder_settlement_decision() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE expected jsonb;
BEGIN
 IF EXISTS(SELECT 1 FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=NEW.diagnostic_id)
 THEN RAISE EXCEPTION 'diagnostic already decided on the general path' USING ERRCODE='23514'; END IF;
 expected:=public.prepare_v11_shareholder_settlement_decision(NEW.decided_by,NEW.diagnostic_id,NEW.candidate_hash,NEW.source_digest,NEW.decision,NEW.exception_digest);
 IF NEW.plan IS DISTINCT FROM expected OR NEW.plan_hash IS DISTINCT FROM encode(sha256(convert_to(expected::text,'UTF8')),'hex')
 THEN RAISE EXCEPTION 'shareholder settlement decision plan mismatch' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_shareholder_settlement_decision() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_shareholder_settlement_decision BEFORE INSERT ON public.settlement_v11_shareholder_decisions
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_shareholder_settlement_decision();

CREATE FUNCTION public.decide_v11_shareholder_settlement(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_source_digest text,
 p_decision text,p_exception_digest text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; saved public.settlement_v11_shareholder_decisions%ROWTYPE; plan jsonb; ex public.settlement_v11_shareholder_exceptions%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_shareholder_settlement_approval_enabled() THEN RAISE EXCEPTION 'shareholder settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent financial approval transaction required' USING ERRCODE='25001'; END IF;
 IF p_diagnostic IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_source_digest IS NULL OR p_source_digest !~ '^[0-9a-f]{64}$'
 OR p_decision IS NULL OR p_decision NOT IN ('approve_settlement','return_for_correction')
 OR (p_decision='approve_settlement' AND (p_exception_digest IS NULL OR p_exception_digest !~ '^[0-9a-f]{64}$'))
 OR (p_decision='return_for_correction' AND p_exception_digest IS NOT NULL)
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid shareholder settlement decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO saved FROM public.settlement_v11_shareholder_decisions WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF saved.candidate_hash<>p_candidate_hash OR saved.source_digest<>p_source_digest OR saved.decided_by<>p_actor OR saved.decision<>p_decision
  OR saved.exception_digest IS DISTINCT FROM p_exception_digest OR saved.reason<>btrim(p_reason)
  THEN RAISE EXCEPTION 'shareholder settlement decision conflict' USING ERRCODE='40001'; END IF;
 ELSE
  plan:=public.prepare_v11_shareholder_settlement_decision(p_actor,d.id,p_candidate_hash,p_source_digest,p_decision,p_exception_digest);
  INSERT INTO public.settlement_v11_shareholder_decisions(diagnostic_id,candidate_hash,listing_id,listing_version_id,source_digest,exception_digest,
   decided_by,decision,reason,plan,plan_hash)
  VALUES(d.id,p_candidate_hash,d.listing_id,d.listing_version_id,p_source_digest,p_exception_digest,p_actor,p_decision,btrim(p_reason),plan,
   encode(sha256(convert_to(plan::text,'UTF8')),'hex')) RETURNING * INTO saved;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.shareholder_financial_decision','listing',d.listing_id,
  jsonb_build_object('diagnosticId',d.id,'candidateHash',p_candidate_hash,'sourceDigest',p_source_digest,'planHash',saved.plan_hash,'decision',saved.decision));
  IF saved.exception_digest IS NOT NULL THEN
   SELECT * INTO STRICT ex FROM public.settlement_v11_shareholder_exceptions WHERE diagnostic_id=d.id AND exception_digest=saved.exception_digest;
   INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
   VALUES(p_actor,'user','settlement.v11.shareholder_documentary_exception_accepted','listing',d.listing_id,
   jsonb_build_object('decisionId',saved.diagnostic_id,'exceptionId',ex.diagnostic_id,'diagnosticId',d.id,'planHash',saved.plan_hash,'decidedAt',saved.decided_at,
   'exceptionDigest',ex.exception_digest,'signedBy',ex.signed_by,'signedAt',ex.signed_at,'blockerCode',ex.blocker_code,'approvedBy',p_actor));
  END IF;
 END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'sourceDigest',saved.source_digest,'planHash',saved.plan_hash,
 'decision',saved.decision,'exceptionDigest',saved.exception_digest,'decidedBy',saved.decided_by,'decidedAt',saved.decided_at,
 'financialApproval',saved.decision='approve_settlement','sourceFrozen',false,'postingAuthorized',false,'executionEnabled',false,'settlementStateChanged',false);
END $$;
REVOKE ALL ON FUNCTION public.decide_v11_shareholder_settlement(uuid,uuid,text,text,text,text,text) FROM PUBLIC,shehnat_api_trade;

-- Post-lock revalidation for the future SHS-05 consumer. Writes nothing. Takes the listing lock like
-- prepare, so it is VOLATILE. Fails with 40001 if anything differs from the stored immutable decision.
CREATE FUNCTION public.assert_v11_shareholder_decision_current(p_diagnostic uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE saved public.settlement_v11_shareholder_decisions%ROWTYPE; fresh jsonb;
BEGIN
 IF p_diagnostic IS NULL THEN RAISE EXCEPTION 'invalid diagnostic' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT saved FROM public.settlement_v11_shareholder_decisions WHERE diagnostic_id=p_diagnostic;
 IF saved.decision<>'approve_settlement' THEN RAISE EXCEPTION 'approved shareholder settlement decision required' USING ERRCODE='23514'; END IF;
 fresh:=public.prepare_v11_shareholder_settlement_decision(saved.decided_by,saved.diagnostic_id,saved.candidate_hash,saved.source_digest,saved.decision,saved.exception_digest);
 IF fresh IS DISTINCT FROM saved.plan OR encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM saved.plan_hash
 THEN RAISE EXCEPTION 'shareholder settlement decision is no longer current' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'planHash',saved.plan_hash,'current',true,'postingAuthorized',false,'executionEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.assert_v11_shareholder_decision_current(uuid) FROM PUBLIC,shehnat_api_trade;
COMMIT;
