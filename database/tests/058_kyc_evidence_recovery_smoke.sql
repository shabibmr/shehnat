BEGIN;
DO $$
DECLARE a uuid; b uuid; v uuid; w uuid; x jsonb;
BEGIN
 a:=(public.iam_register_customer('https://recovery.invalid/',uuidv7()::text,uuidv7()::text||'@example.invalid','Test','Test')->>'userId')::uuid;
 b:=(public.iam_register_customer('https://recovery.invalid/',uuidv7()::text,uuidv7()::text||'@example.invalid','Other','Other')->>'userId')::uuid;
 v:=(public.kyc_upload_evidence(a,'photo_id','a.pdf','application/pdf',10,repeat('a',64),'private-a','key')->>'documentVersionId')::uuid;
 w:=(public.kyc_upload_evidence(b,'photo_id','b.pdf','application/pdf',10,repeat('b',64),'private-b','key')->>'documentVersionId')::uuid;
 x:=public.kyc_recover_own_evidence(a);
 IF jsonb_array_length(x->'items')<>1 OR x->'items'->0->>'documentVersionId'<>v::text OR x::text LIKE '%private-%' THEN RAISE EXCEPTION 'recovery isolation failed'; END IF;
 IF public.kyc_recover_own_evidence(b)->'items'->0->>'documentVersionId'<>w::text THEN RAISE EXCEPTION 'cross account recovery failed'; END IF;
 UPDATE public.documents SET status='inactive' WHERE id=(SELECT document_id FROM public.document_versions WHERE id=v);
 IF jsonb_array_length(public.kyc_recover_own_evidence(a)->'items')<>0 THEN RAISE EXCEPTION 'inactive evidence exposed'; END IF;
 IF NOT has_function_privilege('shehnat_api_onboarding','public.kyc_recover_own_evidence(uuid)','EXECUTE') THEN RAISE EXCEPTION 'missing grant'; END IF;
END $$;
ROLLBACK;
