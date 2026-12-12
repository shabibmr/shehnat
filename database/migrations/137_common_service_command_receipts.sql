BEGIN;
-- Provisional 101. 100 preserved. New wrappers are operator-only for publication.
CREATE FUNCTION public.legal_admin_command(p_actor uuid,p_operation text,p_payload jsonb,p_key text,p_request_id text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE k public.idempotency_keys%ROWTYPE; h text; result_id uuid; receipt jsonb;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_operation IS NULL OR p_operation NOT IN ('legal.draft','legal.publish') OR p_payload IS NULL OR jsonb_typeof(p_payload)<>'object' OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid request' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id JOIN public.roles r ON r.id=ur.role_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND ur.revoked_at IS NULL AND r.is_active AND r.code='owner' FOR SHARE OF u,ur,r;
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('legal-admin:'||p_actor::text||':'||p_operation||':'||p_key,0));
 h:=encode(sha256(convert_to(p_payload::text,'UTF8')),'hex');
 SELECT * INTO k FROM public.idempotency_keys WHERE actor_id=p_actor AND operation=p_operation AND key=p_key;
 IF FOUND THEN
  IF k.request_hash<>h OR k.status<>'completed' THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN k.response_body;
 END IF;
 IF p_operation='legal.draft' THEN
  IF (p_payload-ARRAY['code','locale','title','body'])<>'{}'::jsonb THEN RAISE EXCEPTION 'invalid draft payload' USING ERRCODE='22023'; END IF;
  result_id:=public.create_legal_document_draft(p_actor,p_payload->>'code',p_payload->>'locale',p_payload->>'title',p_payload->>'body',p_request_id);
 ELSE
  IF (p_payload-ARRAY['documentId','contentHash'])<>'{}'::jsonb THEN RAISE EXCEPTION 'invalid publication payload' USING ERRCODE='22023'; END IF;
  result_id:=public.publish_legal_document_draft(p_actor,(p_payload->>'documentId')::uuid,p_payload->>'contentHash',p_request_id);
 END IF;
 receipt:=jsonb_build_object('id',result_id,'operation',p_operation);
 INSERT INTO public.idempotency_keys(actor_id,operation,key,request_hash,status,response_status,response_body,completed_at) VALUES(p_actor,p_operation,p_key,h,'completed',200,receipt,clock_timestamp());
 RETURN receipt;
END $$;
REVOKE ALL ON FUNCTION public.legal_admin_command(uuid,text,jsonb,text,text) FROM PUBLIC;

CREATE FUNCTION public.add_own_application_comment(p_actor uuid,p_application uuid,p_body text,p_key text,p_request_id text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE k public.idempotency_keys%ROWTYPE; h text; c public.comments%ROWTYPE; receipt jsonb;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_application IS NULL OR p_body IS NULL OR length(btrim(p_body)) NOT BETWEEN 1 AND 4000 OR p_key IS NULL OR p_key !~ '^[A-Za-z0-9_.:-]{1,100}$' OR p_request_id IS NULL OR p_request_id !~ '^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid comment' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id JOIN public.applications a ON a.party_id=p.id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND a.id=p_application FOR SHARE OF u,p,a;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('application-comment:'||p_actor::text||':'||p_key,0));
 h:=encode(sha256(convert_to(jsonb_build_array(p_application,btrim(p_body))::text,'UTF8')),'hex');
 SELECT * INTO k FROM public.idempotency_keys WHERE actor_id=p_actor AND operation='application.comment' AND key=p_key;
 IF FOUND THEN
  IF k.request_hash<>h OR k.status<>'completed' THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN k.response_body;
 END IF;
 INSERT INTO public.comments(application_id,author_id,visibility,body) VALUES(p_application,p_actor,'participant',btrim(p_body)) RETURNING * INTO c;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES(p_actor,'user','application.comment','comment',c.id,p_request_id,jsonb_build_object('applicationId',p_application));
 receipt:=jsonb_build_object('id',c.id,'applicationId',p_application,'visibility','participant','createdAt',c.created_at);
 INSERT INTO public.idempotency_keys(actor_id,operation,key,request_hash,status,response_status,response_body,completed_at) VALUES(p_actor,'application.comment',p_key,h,'completed',200,receipt,clock_timestamp());
 RETURN receipt;
END $$;
REVOKE ALL ON FUNCTION public.add_own_application_comment(uuid,uuid,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.add_own_application_comment(uuid,uuid,text,text,text) TO shehnat_api_onboarding;
COMMIT;
