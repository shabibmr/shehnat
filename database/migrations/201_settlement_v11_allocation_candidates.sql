BEGIN;
-- Candidate 155. Exact database arithmetic and typed review of a NON-EXECUTABLE
-- v1.1 calculation. Never repin an existing listing or publish a financial rule.
CREATE FUNCTION public.calculate_settlement_v11_reference(
 p_rows jsonb,p_receipts numeric,p_paid numeric,p_unpaid numeric,p_escrow numeric,
 p_pct numeric,p_share_bps integer,p_buyer uuid,p_manager uuid
) RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE cap numeric; gross numeric; fee numeric; net numeric; manager numeric; pool numeric;
 distributable numeric; allocations jsonb; treasury_result numeric; treasury_payout numeric; participant_payout numeric;
 share numeric:=0; reserve numeric:=0; beneficiaries jsonb:='[]'::jsonb; half numeric; calc_state text;
 max_amount constant numeric:=9223372036854775807;
BEGIN
 IF jsonb_typeof(p_rows) IS DISTINCT FROM 'array' OR jsonb_array_length(p_rows) NOT BETWEEN 1 AND 5000
 OR EXISTS(SELECT 1 FROM unnest(ARRAY[p_receipts,p_paid,p_unpaid,p_escrow,p_pct]) n WHERE n IS NULL OR n<0 OR n>max_amount OR trunc(n)<>n)
 OR p_pct NOT BETWEEN 400000 AND 950000 OR p_paid+p_unpaid>max_amount
 OR (p_share_bps IS NULL AND (p_buyer IS NOT NULL OR p_manager IS NOT NULL))
 OR (p_share_bps IS NOT NULL AND (p_share_bps NOT BETWEEN 0 AND 10000 OR (p_buyer IS NULL AND p_manager IS NULL)))
 THEN RAISE EXCEPTION 'invalid v1.1 calculation inputs' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_rows) x WHERE jsonb_typeof(x) IS DISTINCT FROM 'object'
 OR jsonb_typeof(x->'id') IS DISTINCT FROM 'string' OR (x->>'id') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
 OR coalesce(x->>'source','') NOT IN ('investor','manager','treasury')
 OR jsonb_typeof(x->'amount_cents') IS DISTINCT FROM 'string' OR (x->>'amount_cents') !~ '^[1-9][0-9]{0,18}$'
 OR CASE WHEN x->>'source'='treasury' THEN x->'party_id' IS DISTINCT FROM 'null'::jsonb
 ELSE jsonb_typeof(x->'party_id') IS DISTINCT FROM 'string' OR (x->>'party_id') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' END)
 THEN RAISE EXCEPTION 'invalid contribution inputs' USING ERRCODE='22023'; END IF;
 IF (SELECT count(DISTINCT (x->>'id')::uuid) FROM jsonb_array_elements(p_rows) x)<>jsonb_array_length(p_rows)
 THEN RAISE EXCEPTION 'duplicate contribution' USING ERRCODE='22023'; END IF;
 SELECT sum((x->>'amount_cents')::numeric) INTO cap FROM jsonb_array_elements(p_rows) x;
 IF cap>max_amount OR p_escrow<>cap+p_receipts-p_paid THEN RAISE EXCEPTION 'escrow reconciliation mismatch' USING ERRCODE='23514'; END IF;
 gross:=p_receipts-p_paid-p_unpaid; distributable:=p_escrow-p_unpaid;
 IF distributable<0 THEN RETURN jsonb_build_object('state','exceptional_loss_review_required','capital',cap::bigint::text,
 'gross',gross::bigint::text,'escrow',p_escrow::bigint::text,'retained',p_unpaid::bigint::text,'shortfall',(-distributable)::bigint::text,
 'allocations','[]'::jsonb,'executionEnabled',false,'eligibleForApproval',false); END IF;
 -- div and mod avoid numeric division rounding even at the bigint boundary.
 fee:=CASE WHEN gross>0 THEN least(gross,div(p_receipts+50,100)) ELSE 0 END;
 net:=gross-fee;manager:=CASE WHEN net>0 THEN div(net*(1000000-p_pct),1000000) ELSE 0 END;pool:=net-manager;
 WITH src AS (
 SELECT (x->>'id')::uuid id,x->>'source' source,x->>'party_id' party_id,(x->>'amount_cents')::numeric principal
 FROM jsonb_array_elements(p_rows) x
 ), quotas AS (
 SELECT s.*,div(abs(pool)*principal,cap) base,mod(abs(pool)*principal,cap) remainder FROM src s
 ), ranked AS (
 SELECT q.*,row_number() OVER(ORDER BY remainder DESC,id) rank_no,abs(pool)-sum(base) OVER() leftover FROM quotas q
 ), amounts AS (
 SELECT a.*, (base+CASE WHEN rank_no<=leftover THEN 1 ELSE 0 END)*CASE WHEN pool<0 THEN -1 ELSE 1 END amount FROM ranked a
 )
 SELECT jsonb_agg(jsonb_build_object('id',id,'source',source,'partyId',party_id,'capital',principal::bigint::text,
 'result',amount::bigint::text,'payout',(principal+amount)::bigint::text) ORDER BY id),
 coalesce(sum(amount) FILTER(WHERE source='treasury'),0),
 coalesce(sum(principal+amount) FILTER(WHERE source='treasury'),0),
 coalesce(sum(principal+amount) FILTER(WHERE source<>'treasury'),0)
 INTO allocations,treasury_result,treasury_payout,participant_payout FROM amounts;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(allocations) a WHERE (a->>'payout')::numeric<0)
 OR (SELECT sum((a->>'result')::numeric) FROM jsonb_array_elements(allocations) a)<>pool THEN
 RAISE EXCEPTION 'allocation conservation failure' USING ERRCODE='23514'; END IF;
 IF treasury_result>0 AND p_share_bps IS NOT NULL THEN
  share:=div(treasury_result*p_share_bps,10000);reserve:=treasury_result-share;
  IF p_buyer IS NOT NULL AND p_manager IS NOT NULL AND p_buyer<>p_manager THEN
   half:=div(share,2);
   IF share-half>0 THEN beneficiaries:=beneficiaries||jsonb_build_array(jsonb_build_object('partyId',p_buyer,'amount',(share-half)::bigint::text)); END IF;
   IF half>0 THEN beneficiaries:=beneficiaries||jsonb_build_array(jsonb_build_object('partyId',p_manager,'amount',half::bigint::text)); END IF;
  ELSIF share>0 THEN beneficiaries:=jsonb_build_array(jsonb_build_object('partyId',coalesce(p_buyer,p_manager),'amount',share::bigint::text));
  END IF;
 END IF;
 treasury_payout:=treasury_payout-share-reserve;
 IF treasury_payout<0 OR participant_payout+treasury_payout+share+reserve+manager+fee<>distributable THEN
 RAISE EXCEPTION 'distribution conservation failure' USING ERRCODE='23514'; END IF;
 calc_state:=CASE WHEN distributable=0 THEN 'zero_distribution_independent_approval_required' ELSE 'calculated' END;
 RETURN jsonb_build_object('state',calc_state,'capital',cap::bigint::text,'gross',gross::bigint::text,'fee',fee::bigint::text,
 'net',net::bigint::text,'manager',manager::bigint::text,'pool',pool::bigint::text,'escrow',p_escrow::bigint::text,'retained',p_unpaid::bigint::text,
 'distributable',distributable::bigint::text,'allocations',allocations,'treasuryProfit',treasury_result::bigint::text,'treasuryPayout',treasury_payout::bigint::text,
 'participantPayout',participant_payout::bigint::text,'shareholder',share::bigint::text,'reserve',reserve::bigint::text,'shareholderBeneficiaries',beneficiaries,
 'zeroDistribution',distributable=0,'monetaryJournalRequired',distributable<>0,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.calculate_settlement_v11_reference(jsonb,numeric,numeric,numeric,numeric,numeric,integer,uuid,uuid) FROM PUBLIC;

ALTER TABLE public.settlement_expense_liability_evidence ADD CONSTRAINT uq_liability_evidence_identity UNIQUE(diagnostic_id,evidence_hash);
CREATE TABLE public.settlement_v11_allocation_candidates(
 diagnostic_id uuid PRIMARY KEY,
 preparation_hash text NOT NULL,
 liability_hash text NOT NULL,
 financial_rule_version_id uuid NOT NULL REFERENCES public.financial_rule_versions(id),
 maker_id uuid NOT NULL REFERENCES public.users(id),
 candidate jsonb NOT NULL CHECK(jsonb_typeof(candidate)='object'),
 candidate_hash text NOT NULL CHECK(candidate_hash ~ '^[0-9a-f]{64}$'),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,preparation_hash) REFERENCES public.settlement_preparation_evidence(diagnostic_id,evidence_hash),
 FOREIGN KEY(diagnostic_id,liability_hash) REFERENCES public.settlement_expense_liability_evidence(diagnostic_id,evidence_hash),
 UNIQUE(diagnostic_id,candidate_hash),
 CHECK(candidate_hash=encode(sha256(convert_to(candidate::text,'UTF8')),'hex')),
 CHECK(candidate->'financialRuleVersionId' IS NOT DISTINCT FROM to_jsonb(financial_rule_version_id)),
 CHECK(candidate->'executionEnabled' IS NOT DISTINCT FROM 'false'::jsonb AND candidate->'eligibleForApproval' IS NOT DISTINCT FROM 'false'::jsonb)
);
CREATE TABLE public.settlement_v11_candidate_reviews(
 diagnostic_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 reviewer_id uuid NOT NULL REFERENCES public.users(id),
 disposition text NOT NULL CHECK(disposition IN ('calculation_checked','return_for_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,candidate_hash) REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id,candidate_hash)
);
ALTER TABLE public.settlement_v11_allocation_candidates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_candidate_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_allocation_candidates,public.settlement_v11_candidate_reviews FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_candidate BEFORE UPDATE OR DELETE ON public.settlement_v11_allocation_candidates FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_candidate_truncate BEFORE TRUNCATE ON public.settlement_v11_allocation_candidates FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_review BEFORE UPDATE OR DELETE ON public.settlement_v11_candidate_reviews FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_review_truncate BEFORE TRUNCATE ON public.settlement_v11_candidate_reviews FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Same locked listing and immutable source revision. No child row locks or journal writes.
CREATE FUNCTION public.build_settlement_v11_candidate(p_diagnostic uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.settlement_preparation_evidence%ROWTYPE; d public.settlement_diagnostic_revisions%ROWTYPE;
 e public.settlement_expense_liability_evidence%ROWTYPE; sh public.listing_shareholder_approvals%ROWTYPE;
 listing jsonb; contributions jsonb; calculation jsonb; current_liabilities jsonb;
 bps integer; buyer uuid; manager uuid; blockers jsonb;
BEGIN
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_diagnostic;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=p_diagnostic;
 listing:=p.evidence#>'{snapshot,listing}';contributions:=p.evidence#>'{snapshot,contributions}';
 current_liabilities:=public.settlement_expense_liability_snapshot(p.listing_id,p.listing_version_id);
 IF encode(sha256(convert_to(current_liabilities::text,'UTF8')),'hex')<>e.evidence_hash
 OR EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions n WHERE n.listing_id=p.listing_id AND n.revision>d.revision)
 THEN RAISE EXCEPTION 'stale liability or preparation evidence' USING ERRCODE='40001'; END IF;
 IF (e.evidence->>'invalidEvidenceCount')::integer<>0 OR (d.evidence->>'refundCents')::numeric<>0
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(contributions) c WHERE c->'journal_valid' IS DISTINCT FROM 'true'::jsonb
 OR c->'refunded' IS DISTINCT FROM 'false'::jsonb OR c->>'listing_version_id' IS DISTINCT FROM p.listing_version_id::text
 OR (c->>'source'='manager' AND c->>'party_id' IS DISTINCT FROM listing->>'manager_party_id'))
 OR EXISTS(SELECT 1 FROM jsonb_array_elements((p.evidence#>'{snapshot,receipts}')||(p.evidence#>'{snapshot,payments}')) c WHERE c->'journal_valid' IS DISTINCT FROM 'true'::jsonb)
 OR (SELECT coalesce(sum((c->>'amount_cents')::numeric),0) FROM jsonb_array_elements(contributions) c)<>(d.evidence->>'capitalCents')::numeric
 THEN RAISE EXCEPTION 'invalid financial source evidence' USING ERRCODE='23514'; END IF;
 IF listing->'shareholder_listing' IS NOT DISTINCT FROM 'true'::jsonb THEN
  SELECT * INTO sh FROM public.listing_shareholder_approvals WHERE listing_version_id=p.listing_version_id;
  IF NOT FOUND OR sh.rule_version_id<>e.financial_rule_version_id THEN RAISE EXCEPTION 'missing pinned shareholder evidence' USING ERRCODE='23514'; END IF;
  bps:=sh.shareholder_share_bps;buyer:=sh.buyer_party_id;
  IF sh.manager_shareholder THEN manager:=(listing->>'manager_party_id')::uuid; END IF;
 ELSIF listing->'shareholder_listing' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'invalid shareholder classification' USING ERRCODE='23514'; END IF;
 calculation:=public.calculate_settlement_v11_reference(contributions,(d.evidence->>'receiptCents')::numeric,
 (e.evidence->>'paidCostCents')::numeric,(e.evidence->>'unpaidCostCents')::numeric,(e.evidence->>'escrowCents')::numeric,
 (listing->>'pool_pct_millionths')::numeric,bps,buyer,manager);
 blockers:=p.evidence->'blockers'||jsonb_build_array('v11_rule_activation_and_active_listing_transition_not_authorized','full_writer_lock_and_posting_validation_pending');
 IF bps IS NOT NULL THEN blockers:=blockers||jsonb_build_array('related_party_and_sharia_documentary_verification_pending'); END IF;
 RETURN jsonb_build_object('diagnosticId',p.diagnostic_id,'listingId',p.listing_id,'listingVersionId',p.listing_version_id,
 'financialRuleVersionId',e.financial_rule_version_id,'pinnedCalculationVersion',e.evidence->>'calculationVersion',
 'ruleParametersHash',e.evidence->>'ruleParametersHash','termsHash',e.evidence->>'termsHash',
 'referencePolicy','SHEHNAT-FBR-001-v1.1','preparationHash',p.evidence_hash,'liabilityHash',e.evidence_hash,
 'shareholderShareBps',bps,'buyerPartyId',buyer,'managerShareholderPartyId',manager,
 'calculation',calculation,'blockers',blockers,'sourceFrozen',false,'retentionEnforced',false,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.build_settlement_v11_candidate(uuid) FROM PUBLIC;

CREATE FUNCTION public.capture_settlement_v11_candidate(p_actor uuid,p_diagnostic uuid,p_preparation_hash text,p_liability_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE; candidate jsonb; digest text;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent candidate transaction required' USING ERRCODE='25001'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 IF d.captured_by<>p_actor THEN RAISE EXCEPTION 'candidate maker mismatch' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 candidate:=public.build_settlement_v11_candidate(d.id);
 IF candidate->>'preparationHash' IS DISTINCT FROM p_preparation_hash OR candidate->>'liabilityHash' IS DISTINCT FROM p_liability_hash
 THEN RAISE EXCEPTION 'candidate evidence mismatch' USING ERRCODE='40001'; END IF;
 digest:=encode(sha256(convert_to(candidate::text,'UTF8')),'hex');
 SELECT * INTO x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF x.candidate_hash<>digest OR x.maker_id<>p_actor THEN RAISE EXCEPTION 'candidate conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_allocation_candidates(diagnostic_id,preparation_hash,liability_hash,financial_rule_version_id,maker_id,candidate,candidate_hash)
  VALUES(d.id,p_preparation_hash,p_liability_hash,(candidate->>'financialRuleVersionId')::uuid,p_actor,candidate,digest);
 END IF;
 RETURN jsonb_build_object('diagnosticId',d.id,'candidateHash',digest,'candidate',candidate,'executionEnabled',false,'eligibleForApproval',false);
END $$;
CREATE FUNCTION public.review_settlement_v11_candidate(p_actor uuid,p_diagnostic uuid,p_hash text,p_disposition text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE; rev public.settlement_v11_candidate_reviews%ROWTYPE; fresh jsonb;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent review transaction required' USING ERRCODE='25001'; END IF;
 PERFORM public.treasury_require_permission(p_actor);
 IF p_disposition IS NULL OR p_disposition NOT IN ('calculation_checked','return_for_correction') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid candidate review' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 IF x.maker_id=p_actor THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 fresh:=public.build_settlement_v11_candidate(d.id);
 IF x.candidate_hash IS DISTINCT FROM p_hash OR encode(sha256(convert_to(fresh::text,'UTF8')),'hex')<>x.candidate_hash
 THEN RAISE EXCEPTION 'stale candidate evidence' USING ERRCODE='40001'; END IF;
 SELECT * INTO rev FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF rev.reviewer_id<>p_actor OR rev.disposition<>p_disposition OR rev.reason<>btrim(p_reason) THEN RAISE EXCEPTION 'candidate already reviewed' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_candidate_reviews(diagnostic_id,candidate_hash,reviewer_id,disposition,reason)
  VALUES(d.id,x.candidate_hash,p_actor,p_disposition,btrim(p_reason)) RETURNING * INTO rev;
 END IF;
 RETURN jsonb_build_object('diagnosticId',d.id,'candidateHash',x.candidate_hash,'disposition',rev.disposition,'reviewedAt',rev.reviewed_at,
 'financialApproval',false,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.capture_settlement_v11_candidate(uuid,uuid,text,text),public.review_settlement_v11_candidate(uuid,uuid,text,text,text) FROM PUBLIC;
COMMIT;
