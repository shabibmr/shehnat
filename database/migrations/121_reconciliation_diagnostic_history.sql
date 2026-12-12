BEGIN;
-- Operator-imported diagnostic artifacts; separate from certified ledger reconciliations.
CREATE TABLE public.reconciliation_diagnostic_history(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 imported_by uuid NOT NULL REFERENCES public.users(id),
 imported_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 report_text text NOT NULL CHECK(octet_length(report_text) BETWEEN 2 AND 8388608),
 sha256_hex text NOT NULL UNIQUE CHECK(sha256_hex ~ '^[0-9a-f]{64}$'),
 CHECK(sha256_hex=encode(sha256(convert_to(report_text,'UTF8')),'hex')),
 CHECK(jsonb_typeof(report_text::jsonb)='object' AND (report_text::jsonb->'releaseCertified') IS NOT DISTINCT FROM 'false'::jsonb));
ALTER TABLE public.reconciliation_diagnostic_history ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.reconciliation_diagnostic_history FROM PUBLIC;
CREATE TRIGGER immutable_reconciliation_diagnostic BEFORE UPDATE OR DELETE ON public.reconciliation_diagnostic_history FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.import_reconciliation_diagnostic(p_actor uuid,p_report text,p_hash text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_report IS NULL OR octet_length(p_report) NOT BETWEEN 2 AND 8388608 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_hash<>encode(sha256(convert_to(p_report,'UTF8')),'hex') THEN RAISE EXCEPTION 'invalid diagnostic artifact' USING ERRCODE='22023'; END IF;
 INSERT INTO public.reconciliation_diagnostic_history(imported_by,report_text,sha256_hex) VALUES(p_actor,p_report,p_hash) ON CONFLICT(sha256_hex) DO NOTHING RETURNING id INTO rid;
 IF rid IS NULL THEN SELECT id INTO rid FROM public.reconciliation_diagnostic_history WHERE sha256_hex=p_hash AND report_text=p_report; END IF;
 IF rid IS NULL THEN RAISE EXCEPTION 'diagnostic hash conflict or concurrent import' USING ERRCODE='40001'; END IF;
 RETURN rid;
END $$;
REVOKE ALL ON FUNCTION public.import_reconciliation_diagnostic(uuid,text,text) FROM PUBLIC;
-- No runtime grant. Imported bytes are not proof of database snapshot provenance.
COMMIT;
