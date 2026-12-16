BEGIN;
-- Provisional; diagnostics remain distinct from financial settlement rows.
ALTER TABLE public.settlement_diagnostic_revisions
 ADD CONSTRAINT diagnostic_evidence_digest_matches CHECK(evidence_hash=encode(sha256(convert_to(evidence::text,'UTF8')),'hex')),
 ADD CONSTRAINT diagnostic_evidence_identity_matches CHECK(
  evidence->'listingId' IS NOT DISTINCT FROM to_jsonb(listing_id) AND
  evidence->'listingVersionId' IS NOT DISTINCT FROM to_jsonb(listing_version_id) AND
  evidence->'executionEnabled' IS NOT DISTINCT FROM 'false'::jsonb AND
  evidence->'eligibleForApproval' IS NOT DISTINCT FROM 'false'::jsonb AND
  evidence->>'coverage' IS NOT DISTINCT FROM 'aggregate_diagnostic_only'),
 ADD CONSTRAINT uq_diagnostic_digest_identity UNIQUE(id,evidence_hash);
ALTER TABLE public.settlement_diagnostic_reviews
 ADD CONSTRAINT fk_review_exact_evidence FOREIGN KEY(diagnostic_id,evidence_hash)
 REFERENCES public.settlement_diagnostic_revisions(id,evidence_hash);
CREATE FUNCTION public.settlement_diagnostic_review_context(p_actor uuid,p_diagnostic uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; l public.listings%ROWTYPE; r public.settlement_diagnostic_reviews%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT l FROM public.listings WHERE id=d.listing_id;
 SELECT * INTO r FROM public.settlement_diagnostic_reviews WHERE diagnostic_id=d.id;
 RETURN jsonb_build_object('diagnosticId',d.id,'listingId',d.listing_id,'revision',d.revision,'evidenceHash',d.evidence_hash,
 'capturedListingVersionId',d.listing_version_id,'currentListingVersionId',l.approved_version_id,
 'listingRevisionChanged',l.approved_version_id IS DISTINCT FROM d.listing_version_id OR l.version::text IS DISTINCT FROM d.evidence->>'listingVersion',
 'reviewDisposition',r.disposition,'independentReviewer',d.captured_by<>p_actor,
 'sourceFreshnessVerified',false,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.settlement_diagnostic_review_context(uuid,uuid) FROM PUBLIC;
-- No runtime grant. Version equality is not evidence of journal freshness.
COMMIT;
