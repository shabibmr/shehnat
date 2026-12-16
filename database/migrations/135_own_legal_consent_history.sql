BEGIN;
-- Provisional 099. Own historical acceptance receipts only; no publication or consent mutation.
CREATE FUNCTION public.list_own_legal_consents(p_actor uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; next_id uuid;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 50 THEN RAISE EXCEPTION 'invalid page' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',q.id,'legalDocumentId',q.legal_document_id,'code',q.code,'locale',q.locale,'revision',q.revision,'contentHash',q.content_hash,'acceptedAt',q.accepted_at) ORDER BY q.id DESC),'[]'::jsonb) INTO items
 FROM (SELECT c.id,c.legal_document_id,c.accepted_at,d.code,d.locale,d.revision,d.content_hash FROM public.user_consents c JOIN public.legal_documents d ON d.id=c.legal_document_id WHERE c.user_id=p_actor AND (p_before IS NULL OR c.id<p_before) ORDER BY c.id DESC LIMIT p_limit+1) q;
 IF jsonb_array_length(items)>p_limit THEN items:=items-p_limit;next_id:=(items->(p_limit-1)->>'id')::uuid; END IF;
 RETURN jsonb_build_object('items',items,'nextBefore',next_id);
END $$;
REVOKE ALL ON FUNCTION public.list_own_legal_consents(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.list_own_legal_consents(uuid,uuid,integer) TO shehnat_api_onboarding;
COMMIT;
