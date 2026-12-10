BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_api_onboarding','public.staff_application_review(uuid,uuid,text,text,uuid,text)','EXECUTE') OR has_table_privilege('shehnat_api_staff_review','public.document_versions','SELECT') OR has_table_privilege('shehnat_api_staff_review','public.audit_logs','INSERT') THEN RAISE EXCEPTION 'unexpected staff privilege'; END IF;
 BEGIN PERFORM public.staff_application_review(uuidv7(),uuidv7(),'identity_kyc','download',uuidv7(),'test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor authorized'; END IF;
END $$;
ROLLBACK;
