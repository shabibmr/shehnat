BEGIN;
-- Provisional; operator-only metadata and exact original report bytes.
CREATE FUNCTION public.list_reconciliation_diagnostics(p_actor uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; next_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 THEN RAISE EXCEPTION 'invalid page' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'importedAt',q.imported_at,'sha256',q.sha256_hex,'byteCount',q.byte_count,'releaseCertified',false) ORDER BY q.id DESC),'[]'::jsonb) INTO items
 FROM (SELECT h.id,h.imported_at,h.sha256_hex,octet_length(h.report_text) byte_count FROM public.reconciliation_diagnostic_history h WHERE p_before IS NULL OR h.id<p_before ORDER BY h.id DESC LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextBefore',next_id,'provenanceVerified',false);
END $$;
CREATE FUNCTION public.read_reconciliation_diagnostic(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE h public.reconciliation_diagnostic_history%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO h FROM public.reconciliation_diagnostic_history WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF h.sha256_hex<>encode(sha256(convert_to(h.report_text,'UTF8')),'hex') THEN RAISE EXCEPTION 'diagnostic digest mismatch' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('id',h.id,'reportText',h.report_text,'sha256',h.sha256_hex,'provenanceVerified',false,'releaseCertified',false);
END $$;
REVOKE ALL ON FUNCTION public.list_reconciliation_diagnostics(uuid,uuid,integer),public.read_reconciliation_diagnostic(uuid,uuid) FROM PUBLIC;
-- No API/worker grants. Imported artifacts are not source database attestations.
COMMIT;
