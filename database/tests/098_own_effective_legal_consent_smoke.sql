BEGIN;
DO $$
DECLARE u uuid; d uuid; denied boolean:=false;
BEGIN
 IF NOT has_function_privilege('shehnat_api_onboarding','public.read_own_effective_consent(uuid,text,text)','EXECUTE') THEN RAISE EXCEPTION 'missing own consent capability'; END IF;
 BEGIN PERFORM public.read_own_effective_consent(uuidv7(),'terms','en'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor can inspect consent'; END IF;
END $$;
ROLLBACK;
