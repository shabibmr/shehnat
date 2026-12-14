BEGIN;
-- Candidate 152. Durable operator-only evidence, NOT a settlement, source freeze or financial approval.
-- Reuses aggregate diagnostic identities and independent reviewer capabilities.
CREATE TABLE public.settlement_preparation_evidence(
 diagnostic_id uuid PRIMARY KEY,
 diagnostic_hash text NOT NULL CHECK(diagnostic_hash ~ '^[0-9a-f]{64}$'),
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 source_hash text NOT NULL CHECK(source_hash ~ '^[0-9a-f]{64}$'),
 evidence jsonb NOT NULL CHECK(jsonb_typeof(evidence)='object'),
 evidence_hash text NOT NULL CHECK(evidence_hash ~ '^[0-9a-f]{64}$'),
 FOREIGN KEY(diagnostic_id,diagnostic_hash) REFERENCES public.settlement_diagnostic_revisions(id,evidence_hash),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 UNIQUE(diagnostic_id,evidence_hash),
 CHECK(evidence_hash=encode(sha256(convert_to(evidence::text,'UTF8')),'hex')),
 CHECK(evidence->'inputHash' IS NOT DISTINCT FROM to_jsonb(source_hash)),
 CHECK(evidence#>'{snapshot,listing,id}' IS NOT DISTINCT FROM to_jsonb(listing_id)),
 CHECK(evidence#>'{snapshot,listing,approved_version_id}' IS NOT DISTINCT FROM to_jsonb(listing_version_id)),
 CHECK(evidence->'executionEnabled' IS NOT DISTINCT FROM 'false'::jsonb AND evidence->'eligibleForApproval' IS NOT DISTINCT FROM 'false'::jsonb)
);
CREATE TABLE public.settlement_preparation_evidence_reviews(
 diagnostic_id uuid PRIMARY KEY,
 evidence_hash text NOT NULL,
 reviewed_by uuid NOT NULL REFERENCES public.users(id),
 disposition text NOT NULL CHECK(disposition IN ('examined','needs_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,evidence_hash) REFERENCES public.settlement_preparation_evidence(diagnostic_id,evidence_hash)
);
ALTER TABLE public.settlement_preparation_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_preparation_evidence_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_preparation_evidence,public.settlement_preparation_evidence_reviews FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_settlement_preparation BEFORE UPDATE OR DELETE ON public.settlement_preparation_evidence
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_settlement_preparation_truncate BEFORE TRUNCATE ON public.settlement_preparation_evidence
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_settlement_preparation_review BEFORE UPDATE OR DELETE ON public.settlement_preparation_evidence_reviews
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_settlement_preparation_review_truncate BEFORE TRUNCATE ON public.settlement_preparation_evidence_reviews
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.guard_settlement_preparation_evidence() RETURNS trigger
 LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent preparation transaction required' USING ERRCODE='25001'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=NEW.diagnostic_id;
 IF d.listing_id<>NEW.listing_id OR d.listing_version_id<>NEW.listing_version_id OR
 d.evidence->>'listingVersion' IS DISTINCT FROM NEW.evidence#>>'{snapshot,listing,version}' OR
 d.evidence->>'listingStatus' IS DISTINCT FROM NEW.evidence#>>'{snapshot,listing,status}' OR
 d.evidence->>'financialRuleVersionId' IS DISTINCT FROM NEW.evidence#>>'{snapshot,listing,financial_rule_version_id}' OR
 d.evidence->>'escrowCents' IS DISTINCT FROM NEW.evidence#>>'{snapshot,listing,escrow_cents}' THEN
 RAISE EXCEPTION 'diagnostic source identity mismatch' USING ERRCODE='23514'; END IF;
 IF (public.overrun_staff_capabilities(d.captured_by)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_settlement_preparation_evidence BEFORE INSERT ON public.settlement_preparation_evidence
 FOR EACH ROW EXECUTE FUNCTION public.guard_settlement_preparation_evidence();
CREATE FUNCTION public.guard_settlement_preparation_review() RETURNS trigger
 LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent review transaction required' USING ERRCODE='25001'; END IF;
 PERFORM public.treasury_require_permission(NEW.reviewed_by);
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=NEW.diagnostic_id;
 IF d.captured_by=NEW.reviewed_by THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions n WHERE n.listing_id=d.listing_id AND n.revision>d.revision) THEN RAISE EXCEPTION 'stale diagnostic revision' USING ERRCODE='40001'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_settlement_preparation_review BEFORE INSERT ON public.settlement_preparation_evidence_reviews
 FOR EACH ROW EXECUTE FUNCTION public.guard_settlement_preparation_review();
REVOKE ALL ON FUNCTION public.guard_settlement_preparation_evidence(),public.guard_settlement_preparation_review() FROM PUBLIC;
-- No application or worker grant; original settlement and collection guards untouched.
COMMIT;
