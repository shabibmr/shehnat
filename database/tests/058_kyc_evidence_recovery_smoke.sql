BEGIN;
DO $$
DECLARE a uuid; b uuid; v uuid; w uuid; x jsonb; s text; denied boolean;
BEGIN
 a:=(public.iam_register_customer('https://recovery.invalid/',uuidv7()::text,uuidv7()::text||'@example.invalid','Test','Test')->>'userId')::uuid;
 b:=(public.iam_register_customer('https://recovery.invalid/',uuidv7()::text,uuidv7()::text||'@example.invalid','Other','Other')->>'userId')::uuid;
 v:=(public.kyc_upload_evidence(a,'photo_id','a.pdf','application/pdf',10,repeat('a',64),'private-a','key')->>'documentVersionId')::uuid;
 w:=(public.kyc_upload_evidence(b,'photo_id','b.pdf','application/pdf',10,repeat('b',64),'private-b','key')->>'documentVersionId')::uuid;
 x:=public.kyc_recover_own_evidence(a);
 IF jsonb_array_length(x->'items')<>1 OR x->'items'->0->>'documentVersionId'<>v::text OR x::text LIKE '%private-%' THEN RAISE EXCEPTION 'recovery isolation failed'; END IF;
 IF public.kyc_recover_own_evidence(b)->'items'->0->>'documentVersionId'<>w::text THEN RAISE EXCEPTION 'cross account recovery failed'; END IF;
 FOREACH s IN ARRAY ARRAY['pending','rejected'] LOOP
  INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
  SELECT document_id,CASE WHEN s='pending' THEN 2 ELSE 3 END,s||'.pdf','application/pdf',10,repeat('c',64),'private-'||s||a::text,'key',s,a FROM public.document_versions WHERE id=v;
 END LOOP;
 IF jsonb_array_length(public.kyc_recover_own_evidence(a)->'items')<>1 THEN RAISE EXCEPTION 'non-clean scan exposed'; END IF;
 denied:=false;
 BEGIN PERFORM public.kyc_recover_own_evidence(uuidv7()); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor authorized'; END IF;
 IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) acl WHERE p.oid='public.kyc_recover_own_evidence(uuid)'::regprocedure AND acl.grantee=0 AND acl.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'PUBLIC execute exposed'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.kyc_recover_own_evidence(uuid)','EXECUTE') THEN RAISE EXCEPTION 'trade role can recover identity evidence'; END IF;
 UPDATE public.documents SET status='archived' WHERE id=(SELECT document_id FROM public.document_versions WHERE id=v);
 IF jsonb_array_length(public.kyc_recover_own_evidence(a)->'items')<>0 THEN RAISE EXCEPTION 'archived evidence exposed'; END IF;
 IF NOT has_function_privilege('shehnat_api_onboarding','public.kyc_recover_own_evidence(uuid)','EXECUTE') THEN RAISE EXCEPTION 'missing grant'; END IF;
END $$;
ROLLBACK;
