BEGIN;
-- Provisional. Exact authenticated user's consent status for the currently effective legal revision.
CREATE FUNCTION public.read_own_effective_consent(p_actor uuid,p_code text,p_locale text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d jsonb; c public.user_consents%ROWTYPE;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 -- Reuse publication and exact content-digest validation.
 d:=public.read_effective_legal_document(p_code,p_locale);
 SELECT * INTO c FROM public.user_consents WHERE user_id=p_actor AND legal_document_id=(d->>'id')::uuid;
 RETURN jsonb_build_object('legalDocumentId',d->'id','code',d->'code','locale',d->'locale','revision',d->'revision','contentHash',d->'contentHash','accepted',c.id IS NOT NULL,'acceptedAt',c.accepted_at);
END $$;
REVOKE ALL ON FUNCTION public.read_own_effective_consent(uuid,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.read_own_effective_consent(uuid,text,text) TO shehnat_api_onboarding;
COMMIT;
