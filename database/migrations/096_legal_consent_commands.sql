BEGIN;
-- Provisional 096. No publication, policy text or legal acceptance on behalf of users.
CREATE FUNCTION public.read_effective_legal_document(p_code text,p_locale text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.legal_documents%ROWTYPE;
BEGIN
 IF p_code IS NULL OR p_code !~ '^[A-Za-z0-9_.-]{1,80}$' OR p_locale IS NULL OR p_locale !~ '^[A-Za-z0-9-]{1,35}$' THEN RAISE EXCEPTION 'invalid legal document identity' USING ERRCODE='22023'; END IF;
 SELECT * INTO d FROM public.legal_documents WHERE code=p_code AND locale=p_locale AND status='published' AND effective_from<=statement_timestamp();
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF length(btrim(d.title))=0 OR length(btrim(d.body))=0 OR octet_length(d.body)>524288 OR d.content_hash<>encode(sha256(convert_to(d.body,'UTF8')),'hex') THEN RAISE EXCEPTION 'legal document requires content review' USING ERRCODE='55000'; END IF;
 RETURN jsonb_build_object('id',d.id,'code',d.code,'locale',d.locale,'revision',d.revision,'title',d.title,'body',d.body,'contentHash',d.content_hash,'effectiveFrom',d.effective_from);
END $$;
CREATE FUNCTION public.accept_effective_legal_document(p_actor uuid,p_document uuid,p_content_hash text,p_key text,p_request_id text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.legal_documents%ROWTYPE; c public.user_consents%ROWTYPE; k public.idempotency_keys%ROWTYPE; h text; receipt jsonb;
BEGIN
 IF p_document IS NULL OR p_content_hash IS NULL OR p_content_hash !~ '^[0-9a-f]{64}$' OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid consent request' USING ERRCODE='22023'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 PERFORM 1 FROM public.users WHERE id=p_actor AND status='active' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 h:=encode(sha256(convert_to(jsonb_build_array(p_document,p_content_hash)::text,'UTF8')),'hex');
 SELECT * INTO k FROM public.idempotency_keys WHERE actor_id=p_actor AND operation='legal.accept' AND key=p_key;
 IF FOUND THEN
  IF k.request_hash<>h OR k.status<>'completed' THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN k.response_body;
 END IF;
 SELECT * INTO d FROM public.legal_documents WHERE id=p_document FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF d.status<>'published' OR d.effective_from>transaction_timestamp() OR d.content_hash<>p_content_hash THEN RAISE EXCEPTION 'legal revision stale' USING ERRCODE='40001'; END IF;
 IF length(btrim(d.title))=0 OR length(btrim(d.body))=0 OR octet_length(d.body)>524288 OR d.content_hash<>encode(sha256(convert_to(d.body,'UTF8')),'hex') THEN RAISE EXCEPTION 'legal document requires content review' USING ERRCODE='55000'; END IF;
 SELECT * INTO c FROM public.user_consents WHERE user_id=p_actor AND legal_document_id=d.id;
 IF NOT FOUND THEN
  INSERT INTO public.user_consents(user_id,legal_document_id,request_id) VALUES(p_actor,d.id,p_request_id) RETURNING * INTO c;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
  VALUES(p_actor,'user','legal.accept','user_consent',c.id,p_request_id,jsonb_build_object('legalDocumentId',d.id,'revision',d.revision,'contentHash',d.content_hash));
 END IF;
 receipt:=jsonb_build_object('id',c.id,'legalDocumentId',d.id,'contentHash',d.content_hash,'acceptedAt',c.accepted_at);
 INSERT INTO public.idempotency_keys(actor_id,operation,key,request_hash,status,response_status,response_body,completed_at)
 VALUES(p_actor,'legal.accept',p_key,h,'completed',200,receipt,clock_timestamp());
 RETURN receipt;
END $$;
REVOKE ALL ON FUNCTION public.read_effective_legal_document(text,text),public.accept_effective_legal_document(uuid,uuid,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.read_effective_legal_document(text,text),public.accept_effective_legal_document(uuid,uuid,text,text,text) TO shehnat_api_onboarding;
COMMIT;
