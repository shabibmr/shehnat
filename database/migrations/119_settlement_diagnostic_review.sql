BEGIN;
-- Nonfinancial evidence review ONLY. Does not modify settlement status or financial rules.
CREATE TABLE public.settlement_diagnostic_reviews(
 diagnostic_id uuid PRIMARY KEY REFERENCES public.settlement_diagnostic_revisions(id),
 reviewed_by uuid NOT NULL REFERENCES public.users(id),
 evidence_hash text NOT NULL CHECK(evidence_hash ~ '^[0-9a-f]{64}$'),
 disposition text NOT NULL CHECK(disposition IN ('examined','needs_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp());
ALTER TABLE public.settlement_diagnostic_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_diagnostic_reviews FROM PUBLIC;
CREATE TRIGGER immutable_settlement_diagnostic_review BEFORE UPDATE OR DELETE ON public.settlement_diagnostic_reviews FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.review_settlement_diagnostic(p_actor uuid,p_id uuid,p_hash text,p_disposition text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; r public.settlement_diagnostic_reviews%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_disposition IS NULL OR p_disposition NOT IN ('examined','needs_correction') OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid review' USING ERRCODE='22023'; END IF;
 SELECT * INTO d FROM public.settlement_diagnostic_revisions WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF d.captured_by=p_actor THEN RAISE EXCEPTION 'independent reviewer required' USING ERRCODE='42501'; END IF;
 IF d.evidence_hash<>p_hash THEN RAISE EXCEPTION 'stale diagnostic hash' USING ERRCODE='40001'; END IF;
 SELECT * INTO r FROM public.settlement_diagnostic_reviews WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF r.reviewed_by IS DISTINCT FROM p_actor OR r.disposition<>p_disposition OR r.reason<>btrim(p_reason) THEN RAISE EXCEPTION 'diagnostic already reviewed' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_diagnostic_reviews(diagnostic_id,reviewed_by,evidence_hash,disposition,reason) VALUES(d.id,p_actor,p_hash,p_disposition,btrim(p_reason)) RETURNING * INTO r;
 END IF;
 RETURN jsonb_build_object('diagnosticId',d.id,'disposition',r.disposition,'reviewedAt',r.reviewed_at,'executionEnabled',false,'eligibleForApproval',false);
END $$;
CREATE FUNCTION public.staff_settlement_diagnostics(p_actor uuid,p_listing uuid,p_before integer,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE caps jsonb; items jsonb; next_revision integer;
BEGIN
 caps:=public.overrun_staff_capabilities(p_actor);
 IF NOT (coalesce((caps->>'operations')::boolean,false) OR coalesce((caps->>'finance')::boolean,false)) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 OR (p_before IS NOT NULL AND p_before<1) THEN RAISE EXCEPTION 'invalid page' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'listingVersionId',q.listing_version_id,'revision',q.revision,'capturedAt',q.captured_at,'evidenceHash',q.evidence_hash,'evidence',q.evidence,'reviewDisposition',q.disposition) ORDER BY q.revision DESC),'[]'::jsonb) INTO items
 FROM (SELECT d.*,r.disposition FROM public.settlement_diagnostic_revisions d LEFT JOIN public.settlement_diagnostic_reviews r ON r.diagnostic_id=d.id WHERE d.listing_id=p_listing AND (p_before IS NULL OR d.revision<p_before) ORDER BY d.revision DESC LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_revision:=(items->(p_limit-1)->>'revision')::integer; END IF;
 RETURN jsonb_build_object('items',items,'nextBefore',next_revision,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.review_settlement_diagnostic(uuid,uuid,text,text,text),public.staff_settlement_diagnostics(uuid,uuid,integer,integer) FROM PUBLIC;
-- Only read capability is exposed to existing staff API. Capture/review mutations stay operator-only.
GRANT EXECUTE ON FUNCTION public.staff_settlement_diagnostics(uuid,uuid,integer,integer) TO shehnat_api_trade;
COMMIT;
