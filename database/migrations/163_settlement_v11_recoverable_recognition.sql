BEGIN;
-- Provisional 158. Disabled by default; no settlement posting or wallet movement.
-- Recognition is a listing-specific operational recoverable subledger entry,
-- not a general ledger asset posting or authority to collect, offset or debit.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_correction_recoverable_recognition_enabled','false','boolean','finance',false);

CREATE TABLE public.settlement_v11_recoverables(
 adjustment_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 settlement_version_id uuid NOT NULL REFERENCES public.settlement_versions(id),
 beneficiary_party_id uuid NOT NULL REFERENCES public.parties(id),
 amount_cents bigint NOT NULL CHECK(amount_cents>0),
 approved_by uuid NOT NULL REFERENCES public.users(id),
 evidence_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 evidence_sha256 text NOT NULL CHECK(evidence_sha256 ~ '^[0-9a-f]{64}$'),
 approval_reason text NOT NULL CHECK(length(btrim(approval_reason)) BETWEEN 1 AND 1000),
 recognized_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(adjustment_id,candidate_hash) REFERENCES public.settlement_v11_correction_candidates(adjustment_id,candidate_hash),
 -- Fail closed on any subsequent correction for the same original payout.
 -- Cumulative adjustment/reversal sequencing requires a separate accepted design.
 UNIQUE(settlement_version_id,beneficiary_party_id)
);
ALTER TABLE public.settlement_v11_recoverables ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_recoverables FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_recoverable BEFORE UPDATE OR DELETE ON public.settlement_v11_recoverables
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recoverable_truncate BEFORE TRUNCATE ON public.settlement_v11_recoverables
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.settlement_v11_recoverable_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings
 WHERE key='finance.v11_correction_recoverable_recognition_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.settlement_v11_recoverable_enabled() FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_settlement_v11_recoverable() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_correction_candidates%ROWTYPE; src jsonb; doc_hash text;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN
  RAISE EXCEPTION 'recoverable recognition requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF NOT public.settlement_v11_recoverable_enabled() THEN
  RAISE EXCEPTION 'correction recoverable recognition disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.treasury_require_permission(NEW.approved_by);
 SELECT * INTO STRICT c FROM public.settlement_v11_correction_candidates WHERE adjustment_id=NEW.adjustment_id;
 IF c.maker_id=NEW.approved_by THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 IF c.candidate_hash IS DISTINCT FROM NEW.candidate_hash
 OR c.settlement_version_id IS DISTINCT FROM NEW.settlement_version_id
 OR c.beneficiary_party_id IS DISTINCT FROM NEW.beneficiary_party_id
 OR c.proposed_recoverable_cents<=0 OR NEW.amount_cents IS DISTINCT FROM c.proposed_recoverable_cents
 OR c.proposed_additional_credit_cents<>0
 THEN RAISE EXCEPTION 'recoverable correction identity mismatch' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.settlement_v11_correction_reviews r WHERE r.adjustment_id=c.adjustment_id
 AND r.candidate_hash=c.candidate_hash AND r.disposition='evidence_examined' AND r.reviewer_id<>c.maker_id)
 THEN RAISE EXCEPTION 'independent correction examination required' USING ERRCODE='42501'; END IF;
 -- Lock the original listing and only the immutable journal's account set in
 -- existing UUID order. No ledger post or subsequent child row lock here.
 PERFORM 1 FROM public.listings WHERE id=(c.source->>'listingId')::uuid FOR UPDATE;
 PERFORM a.id FROM public.ledger_accounts a JOIN public.ledger_entries e ON e.account_id=a.id
 WHERE e.transaction_id=c.original_journal_id ORDER BY a.id FOR UPDATE OF a;
 src:=public.settlement_correction_v11_source(c.settlement_id,c.beneficiary_party_id);
 IF encode(sha256(convert_to(src::text,'UTF8')),'hex') IS DISTINCT FROM c.source_hash
 THEN RAISE EXCEPTION 'original correction source changed' USING ERRCODE='40001'; END IF;
 -- Existing immutable document version and relationship are checked; SHA match
 -- alone is insufficient. Human financial approval attests the corrected amount.
 -- No assertion that a malware scan establishes accounting correctness.
 SELECT dv.sha256::text INTO doc_hash FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id
 WHERE dv.id=NEW.evidence_version_id AND dv.scan_status='clean' AND d.status='active'
 AND (EXISTS(SELECT 1 FROM public.document_links dl WHERE dl.document_version_id=dv.id
 AND dl.listing_version_id=(c.source->>'listingVersionId')::uuid)
 OR EXISTS(SELECT 1 FROM public.shipment_sale_evidence e JOIN public.shipments sh ON sh.id=e.shipment_id
 WHERE e.document_version_id=dv.id AND sh.listing_version_id=(c.source->>'listingVersionId')::uuid));
 IF doc_hash IS NULL OR doc_hash IS DISTINCT FROM NEW.evidence_sha256
 OR doc_hash IS DISTINCT FROM c.candidate->>'assertedEvidenceHash'
 THEN RAISE EXCEPTION 'clean listing-bound correction evidence required' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_settlement_v11_recoverable() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_recoverable BEFORE INSERT ON public.settlement_v11_recoverables
 FOR EACH ROW EXECUTE FUNCTION public.guard_settlement_v11_recoverable();

-- Typed financial decision and recognition are one atomic insert, with audit.
-- No arbitrary amount, wallet or accounting destination is accepted as input.
-- The evidence examiner's decision is not itself a financial approval.
CREATE FUNCTION public.approve_settlement_v11_recoverable(p_actor uuid,p_adjustment uuid,p_candidate_hash text,
 p_evidence_version uuid,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE c public.settlement_v11_correction_candidates%ROWTYPE; r public.settlement_v11_recoverables%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN
  RAISE EXCEPTION 'recoverable recognition requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF p_adjustment IS NULL OR p_evidence_version IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$'
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid recoverable approval' USING ERRCODE='22023'; END IF;
 IF NOT public.settlement_v11_recoverable_enabled() AND NOT EXISTS(
 SELECT 1 FROM public.settlement_v11_recoverables WHERE adjustment_id=p_adjustment)
 THEN RAISE EXCEPTION 'correction recoverable recognition disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT c FROM public.settlement_v11_correction_candidates WHERE adjustment_id=p_adjustment;
 IF c.maker_id=p_actor THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 IF p_candidate_hash IS DISTINCT FROM c.candidate_hash THEN RAISE EXCEPTION 'recoverable candidate mismatch' USING ERRCODE='40001'; END IF;
 PERFORM 1 FROM public.listings WHERE id=(c.source->>'listingId')::uuid FOR UPDATE;
 SELECT * INTO r FROM public.settlement_v11_recoverables WHERE adjustment_id=p_adjustment;
 IF FOUND THEN
  IF r.candidate_hash<>p_candidate_hash OR r.approved_by<>p_actor OR r.evidence_version_id<>p_evidence_version
  OR r.approval_reason<>btrim(p_reason) THEN RAISE EXCEPTION 'recoverable approval conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_recoverables(adjustment_id,candidate_hash,settlement_version_id,beneficiary_party_id,
  amount_cents,approved_by,evidence_version_id,evidence_sha256,approval_reason)
  VALUES(c.adjustment_id,c.candidate_hash,c.settlement_version_id,c.beneficiary_party_id,c.proposed_recoverable_cents,
  p_actor,p_evidence_version,c.candidate->>'assertedEvidenceHash',btrim(p_reason)) RETURNING * INTO r;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.correction.recoverable.approve','settlement',c.settlement_id,
  jsonb_build_object('adjustmentId',r.adjustment_id,'candidateHash',r.candidate_hash,
  'evidenceVersionId',r.evidence_version_id,'amountCents',r.amount_cents::text));
 END IF;
 RETURN jsonb_build_object('adjustmentId',r.adjustment_id,'candidateHash',r.candidate_hash,'decision','recognize_recoverable',
 'recognizedCents',r.amount_cents::text,'recognizedAt',r.recognized_at,'financialApproval',true,
 'receivableRecognized',true,'generalLedgerPosted',false,'collectionAuthorized',false,'postingAuthorized',false,'offsetApplied',false);
END $$;
REVOKE ALL ON FUNCTION public.approve_settlement_v11_recoverable(uuid,uuid,text,uuid,text) FROM PUBLIC,shehnat_api_trade;

-- Current read-only subledger projection. No discharge has been implemented:
-- it cannot claim a verified external recovery or net of other wallet payments.
CREATE FUNCTION public.read_settlement_v11_recoverable(p_actor uuid,p_adjustment uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.settlement_v11_recoverables%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO r FROM public.settlement_v11_recoverables WHERE adjustment_id=p_adjustment;
 IF NOT FOUND THEN RETURN jsonb_build_object('adjustmentId',p_adjustment,'state','not_recognized'); END IF;
 RETURN jsonb_build_object('adjustmentId',r.adjustment_id,'state','recognized_recovery_pending','candidateHash',r.candidate_hash,
 'settlementVersionId',r.settlement_version_id,'beneficiaryPartyId',r.beneficiary_party_id,
 'recognizedCents',r.amount_cents::text,'recordedRecoveryCents','0','recordedOutstandingCents',r.amount_cents::text,
 'recognizedAt',r.recognized_at,'recoveryRecordingEnabled',false,'generalLedgerPosted',false,'offsetApplied',false);
END $$;
REVOKE ALL ON FUNCTION public.read_settlement_v11_recoverable(uuid,uuid) FROM PUBLIC,shehnat_api_trade;
COMMIT;
