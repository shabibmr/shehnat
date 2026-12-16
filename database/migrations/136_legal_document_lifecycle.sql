BEGIN;
-- Provisional migration number. Operator-only candidate: no API grants or legal content.
CREATE FUNCTION public.create_legal_document_draft(p_actor uuid,p_code text,p_locale text,p_title text,p_body text,p_request_id text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE next_revision integer; new_id uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_code IS NULL OR p_code !~ '^[A-Za-z0-9_.-]{1,80}$' OR p_locale IS NULL OR p_locale !~ '^[A-Za-z0-9-]{1,35}$' OR p_title IS NULL OR length(btrim(p_title)) NOT BETWEEN 1 AND 300 OR p_body IS NULL OR length(btrim(p_body))=0 OR octet_length(p_body)>524288 OR p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid legal document' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('legal-document:'||p_code||':'||p_locale,0));
 SELECT coalesce(max(revision),0)+1 INTO next_revision FROM public.legal_documents WHERE code=p_code AND locale=p_locale;
 INSERT INTO public.legal_documents(code,locale,revision,title,body,content_hash,created_by)
 VALUES(p_code,p_locale,next_revision,p_title,p_body,encode(sha256(convert_to(p_body,'UTF8')),'hex'),p_actor) RETURNING id INTO new_id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','legal.draft.create','legal_document',new_id,p_request_id,jsonb_build_object('revision',next_revision));
 RETURN new_id;
END $$;
CREATE FUNCTION public.publish_legal_document_draft(p_actor uuid,p_document uuid,p_hash text,p_request_id text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.legal_documents%ROWTYPE; effective_time timestamptz;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_document IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid publication request' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.legal_documents WHERE id=p_document;
 PERFORM pg_advisory_xact_lock(hashtextextended('legal-document:'||d.code||':'||d.locale,0));
 SELECT * INTO STRICT d FROM public.legal_documents WHERE id=p_document FOR UPDATE;
 IF d.status<>'draft' OR d.content_hash<>p_hash OR d.content_hash<>encode(sha256(convert_to(d.body,'UTF8')),'hex') OR length(btrim(d.title))=0 OR length(btrim(d.body))=0 OR octet_length(d.body)>524288 THEN RAISE EXCEPTION 'stale or invalid draft' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.legal_documents WHERE code=d.code AND locale=d.locale AND status IN ('published','retired') AND revision>=d.revision) THEN RAISE EXCEPTION 'stale revision' USING ERRCODE='40001'; END IF;
 effective_time:=clock_timestamp();
 IF EXISTS(SELECT 1 FROM public.legal_documents WHERE code=d.code AND locale=d.locale AND status='published' AND effective_from>=effective_time) THEN RAISE EXCEPTION 'scheduled publication requires review' USING ERRCODE='55000'; END IF;
 UPDATE public.legal_documents SET status='retired',retired_at=effective_time WHERE code=d.code AND locale=d.locale AND status='published';
 UPDATE public.legal_documents SET status='published',effective_from=effective_time,published_by=p_actor WHERE id=d.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','legal.publish','legal_document',d.id,p_request_id,jsonb_build_object('revision',d.revision,'contentHash',p_hash));
 RETURN d.id;
END $$;
REVOKE ALL ON FUNCTION public.create_legal_document_draft(uuid,text,text,text,text,text),public.publish_legal_document_draft(uuid,uuid,text,text) FROM PUBLIC;
COMMIT;
