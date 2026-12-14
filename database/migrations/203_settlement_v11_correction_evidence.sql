BEGIN;
-- Provisional 157: immutable correction evidence, NOT a receivable or posting adapter.
-- No change to migration 007, existing financial gates, rules, or runtime capabilities.
CREATE FUNCTION public.settlement_correction_v11_amounts(p_original bigint,p_corrected bigint)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF p_original IS NULL OR p_corrected IS NULL OR p_original<0 OR p_corrected<0 THEN
  RAISE EXCEPTION 'invalid correction amounts' USING ERRCODE='22023';
 END IF;
 RETURN jsonb_build_object('originalCents',p_original::text,'correctedCents',p_corrected::text,
 'additionalCreditCents',greatest(p_corrected-p_original,0)::text,
 'proposedRecoverableCents',greatest(p_original-p_corrected,0)::text,
 'confirmedRecoveredCents','0','automaticWalletDebitCents','0','offsetApplied',false);
END $$;
REVOKE ALL ON FUNCTION public.settlement_correction_v11_amounts(bigint,bigint) FROM PUBLIC,shehnat_api_trade;

-- Source comes from the original posted version and exact account-level journal,
-- not a caller-supplied payout or current wallet balance. Historical rules are
-- not reinterpreted. Future zero-distribution and historical correction paths
-- need their separately accepted source contracts.
CREATE FUNCTION public.settlement_correction_v11_source(p_settlement uuid,p_party uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.settlements%ROWTYPE; v public.settlement_versions%ROWTYPE;
 t public.ledger_transactions%ROWTYPE; escrow uuid; payout bigint; expected jsonb; actual jsonb; distributions jsonb;
BEGIN
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 IF s.status<>'posted' OR s.approved_version_id IS NULL OR s.ledger_transaction_id IS NULL THEN
  RAISE EXCEPTION 'original posted settlement required' USING ERRCODE='55000';
 END IF;
 SELECT * INTO STRICT v FROM public.settlement_versions WHERE id=s.approved_version_id AND settlement_id=s.id;
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions lv JOIN public.financial_rule_versions r ON r.id=lv.financial_rule_version_id
 WHERE lv.id=s.listing_version_id AND lv.listing_id=s.listing_id AND r.id=v.financial_rule_version_id
 AND r.status='approved' AND r.calculation_version='SHEHNAT-FBR-001-v1.1' AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1')
 THEN RAISE EXCEPTION 'original pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT t FROM public.ledger_transactions WHERE id=s.ledger_transaction_id;
 IF t.status<>'posted' OR t.reverses_transaction_id IS NOT NULL
 OR EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id AND z.status='posted')
 THEN RAISE EXCEPTION 'original journal is not unreversed and posted' USING ERRCODE='23514'; END IF;
 SELECT a.id INTO STRICT escrow FROM public.ledger_accounts a WHERE a.kind='escrow' AND a.listing_id=s.listing_id;
 IF EXISTS(SELECT 1 FROM public.settlement_distributions d JOIN public.ledger_accounts a ON a.id=d.destination_account_id
 WHERE d.settlement_version_id=v.id AND (a.id=escrow OR
 (d.beneficiary_party_id IS NOT NULL AND (a.kind<>'wallet' OR a.party_id IS DISTINCT FROM d.beneficiary_party_id))))
 THEN RAISE EXCEPTION 'original distribution destination mismatch' USING ERRCODE='23514'; END IF;
 SELECT coalesce(sum(d.amount_cents),0)::bigint INTO payout
 FROM public.settlement_distributions d WHERE d.settlement_version_id=v.id AND d.beneficiary_party_id=p_party;
 IF payout<=0 THEN RAISE EXCEPTION 'original positive beneficiary distribution required' USING ERRCODE='23514'; END IF;
 SELECT jsonb_agg(jsonb_build_object('accountId',account_id,'amountCents',amount::text) ORDER BY account_id)
 INTO expected FROM (
 SELECT d.destination_account_id account_id,sum(d.amount_cents) amount FROM public.settlement_distributions d
 WHERE d.settlement_version_id=v.id GROUP BY d.destination_account_id
 UNION ALL SELECT escrow,-sum(d.amount_cents) FROM public.settlement_distributions d WHERE d.settlement_version_id=v.id
 ) e;
 SELECT jsonb_agg(jsonb_build_object('accountId',e.account_id,'amountCents',e.amount_cents::text) ORDER BY e.account_id)
 INTO actual FROM public.ledger_entries e WHERE e.transaction_id=t.id;
 IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'original distribution journal mismatch' USING ERRCODE='23514'; END IF;
 SELECT jsonb_agg(jsonb_build_object('id',d.id,'kind',d.distribution_kind,'partyId',d.beneficiary_party_id,
 'allocationId',d.allocation_id,'accountId',d.destination_account_id,'amountCents',d.amount_cents::text) ORDER BY d.id)
 INTO distributions FROM public.settlement_distributions d WHERE d.settlement_version_id=v.id;
 RETURN jsonb_build_object('settlementId',s.id,'settlementVersionId',v.id,'listingId',s.listing_id,
 'listingVersionId',s.listing_version_id,'financialRuleVersionId',v.financial_rule_version_id,
 'originalInputHash',v.input_hash,'journalId',t.id,'beneficiaryPartyId',p_party,'originalCents',payout::text,
 'distributions',distributions,'journalEntries',actual);
END $$;
REVOKE ALL ON FUNCTION public.settlement_correction_v11_source(uuid,uuid) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_correction_candidates(
 adjustment_id uuid PRIMARY KEY,
 settlement_id uuid NOT NULL REFERENCES public.settlements(id),
 settlement_version_id uuid NOT NULL,
 original_journal_id uuid NOT NULL REFERENCES public.ledger_transactions(id),
 beneficiary_party_id uuid NOT NULL REFERENCES public.parties(id),
 maker_id uuid NOT NULL REFERENCES public.users(id),
 original_cents bigint NOT NULL CHECK(original_cents>0),
 corrected_cents bigint NOT NULL CHECK(corrected_cents>=0),
 proposed_recoverable_cents bigint GENERATED ALWAYS AS (greatest(original_cents-corrected_cents,0)) STORED,
 proposed_additional_credit_cents bigint GENERATED ALWAYS AS (greatest(corrected_cents-original_cents,0)) STORED,
 source jsonb NOT NULL CHECK(jsonb_typeof(source)='object'),
 source_hash text NOT NULL CHECK(source_hash=encode(sha256(convert_to(source::text,'UTF8')),'hex')),
 candidate jsonb NOT NULL CHECK(jsonb_typeof(candidate)='object'),
 candidate_hash text NOT NULL CHECK(candidate_hash=encode(sha256(convert_to(candidate::text,'UTF8')),'hex')),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(settlement_version_id,settlement_id) REFERENCES public.settlement_versions(id,settlement_id),
 UNIQUE(adjustment_id,candidate_hash),
 CHECK(source->>'settlementId' IS NOT DISTINCT FROM settlement_id::text
 AND source->>'settlementVersionId' IS NOT DISTINCT FROM settlement_version_id::text
 AND source->>'journalId' IS NOT DISTINCT FROM original_journal_id::text
 AND source->>'beneficiaryPartyId' IS NOT DISTINCT FROM beneficiary_party_id::text
 AND source->>'originalCents' IS NOT DISTINCT FROM original_cents::text),
 CHECK(candidate->>'adjustmentId' IS NOT DISTINCT FROM adjustment_id::text
 AND candidate->>'makerId' IS NOT DISTINCT FROM maker_id::text
 AND candidate->>'sourceHash' IS NOT DISTINCT FROM source_hash
 AND candidate->'amounts' IS NOT DISTINCT FROM public.settlement_correction_v11_amounts(original_cents,corrected_cents)
 AND candidate->'financialApproval' IS NOT DISTINCT FROM 'false'::jsonb
 AND candidate->'receivableRecognized' IS NOT DISTINCT FROM 'false'::jsonb
 AND candidate->'postingAuthorized' IS NOT DISTINCT FROM 'false'::jsonb)
);
CREATE TABLE public.settlement_v11_correction_reviews(
 adjustment_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 reviewer_id uuid NOT NULL REFERENCES public.users(id),
 disposition text NOT NULL CHECK(disposition IN ('evidence_examined','return_for_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(adjustment_id,candidate_hash) REFERENCES public.settlement_v11_correction_candidates(adjustment_id,candidate_hash)
);
CREATE INDEX ix_v11_correction_source ON public.settlement_v11_correction_candidates(settlement_version_id,beneficiary_party_id);
ALTER TABLE public.settlement_v11_correction_candidates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_correction_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_correction_candidates,public.settlement_v11_correction_reviews FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_correction BEFORE UPDATE OR DELETE ON public.settlement_v11_correction_candidates FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_correction_truncate BEFORE TRUNCATE ON public.settlement_v11_correction_candidates FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_correction_review BEFORE UPDATE OR DELETE ON public.settlement_v11_correction_reviews FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_correction_review_truncate BEFORE TRUNCATE ON public.settlement_v11_correction_reviews FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Operator-only evidence capture. Corrected amount and evidence digest are
-- asserted, not independently attested accounting inputs. Candidates are never
-- summed as balances; multiple proposals cannot create duplicate receivables.
CREATE FUNCTION public.capture_settlement_v11_correction(p_actor uuid,p_adjustment uuid,p_settlement uuid,p_party uuid,
 p_corrected bigint,p_evidence_hash text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.settlements%ROWTYPE; c public.settlement_v11_correction_candidates%ROWTYPE;
 src jsonb; digest text; body jsonb; candidate_digest text; original bigint;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'correction requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_adjustment IS NULL OR p_settlement IS NULL OR p_party IS NULL OR p_corrected IS NULL OR p_corrected<0
 OR p_evidence_hash IS NULL OR p_evidence_hash !~ '^[0-9a-f]{64}$'
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid correction candidate' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 PERFORM 1 FROM public.listings WHERE id=s.listing_id FOR UPDATE;
 src:=public.settlement_correction_v11_source(p_settlement,p_party);
 digest:=encode(sha256(convert_to(src::text,'UTF8')),'hex');
 original:=(src->>'originalCents')::bigint;
 IF original=p_corrected THEN RAISE EXCEPTION 'correction has no amount change' USING ERRCODE='22023'; END IF;
 body:=jsonb_build_object('policy','SHEHNAT-FBR-001-v1.1','adjustmentId',p_adjustment,'makerId',p_actor,
 'sourceHash',digest,'assertedEvidenceHash',p_evidence_hash,'reason',btrim(p_reason),
 'amounts',public.settlement_correction_v11_amounts(original,p_corrected),'sourceAttestationPending',true,
 'financialApproval',false,'receivableRecognized',false,'postingAuthorized',false);
 candidate_digest:=encode(sha256(convert_to(body::text,'UTF8')),'hex');
 INSERT INTO public.settlement_v11_correction_candidates(adjustment_id,settlement_id,settlement_version_id,original_journal_id,
 beneficiary_party_id,maker_id,original_cents,corrected_cents,source,source_hash,candidate,candidate_hash)
 VALUES(p_adjustment,s.id,(src->>'settlementVersionId')::uuid,(src->>'journalId')::uuid,p_party,p_actor,original,p_corrected,src,digest,body,candidate_digest)
 ON CONFLICT(adjustment_id) DO NOTHING RETURNING * INTO c;
 IF NOT FOUND THEN
  SELECT * INTO STRICT c FROM public.settlement_v11_correction_candidates WHERE adjustment_id=p_adjustment;
  IF c.candidate_hash IS DISTINCT FROM candidate_digest THEN RAISE EXCEPTION 'correction identity conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.correction.capture','settlement',s.id,jsonb_build_object('adjustmentId',p_adjustment,'candidateHash',candidate_digest));
 END IF;
 RETURN jsonb_build_object('adjustmentId',c.adjustment_id,'candidateHash',c.candidate_hash,'candidate',c.candidate,'createdAt',c.created_at);
END $$;
CREATE FUNCTION public.review_settlement_v11_correction(p_actor uuid,p_adjustment uuid,p_hash text,p_disposition text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_correction_candidates%ROWTYPE; r public.settlement_v11_correction_reviews%ROWTYPE; src jsonb;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'correction requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 PERFORM public.treasury_require_permission(p_actor);
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_disposition IS NULL
 OR p_disposition NOT IN ('evidence_examined','return_for_correction') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid correction review' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT c FROM public.settlement_v11_correction_candidates WHERE adjustment_id=p_adjustment;
 IF c.maker_id=p_actor THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=(c.source->>'listingId')::uuid FOR UPDATE;
 src:=public.settlement_correction_v11_source(c.settlement_id,c.beneficiary_party_id);
 IF p_hash IS DISTINCT FROM c.candidate_hash OR encode(sha256(convert_to(src::text,'UTF8')),'hex') IS DISTINCT FROM c.source_hash
 THEN RAISE EXCEPTION 'correction source or candidate changed' USING ERRCODE='40001'; END IF;
 INSERT INTO public.settlement_v11_correction_reviews(adjustment_id,candidate_hash,reviewer_id,disposition,reason)
 VALUES(p_adjustment,p_hash,p_actor,p_disposition,btrim(p_reason)) ON CONFLICT(adjustment_id) DO NOTHING RETURNING * INTO r;
 IF NOT FOUND THEN
  SELECT * INTO STRICT r FROM public.settlement_v11_correction_reviews WHERE adjustment_id=p_adjustment;
  IF r.reviewer_id<>p_actor OR r.disposition<>p_disposition OR r.reason<>btrim(p_reason) THEN
   RAISE EXCEPTION 'correction already reviewed' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.correction.examine','settlement',c.settlement_id,jsonb_build_object('adjustmentId',p_adjustment,'candidateHash',p_hash,'disposition',p_disposition));
 END IF;
 RETURN jsonb_build_object('adjustmentId',p_adjustment,'candidateHash',p_hash,'disposition',r.disposition,'reviewedAt',r.reviewed_at,
 'financialApproval',false,'receivableRecognized',false,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.capture_settlement_v11_correction(uuid,uuid,uuid,uuid,bigint,text,text),
 public.review_settlement_v11_correction(uuid,uuid,text,text,text) FROM PUBLIC,shehnat_api_trade;
COMMIT;
