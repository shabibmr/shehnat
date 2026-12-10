BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.kyc_decide_identity(uuid,uuid,integer,text,text,date,uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.kyc_decide_identity(uuid,uuid,integer,text,text,date,uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'financial role has KYC decision privilege'; END IF;
 BEGIN PERFORM public.kyc_decide_identity(uuidv7(),uuidv7(),1,'approve',NULL,NULL,NULL,NULL); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown KYC review accepted'; END IF;
END $$;
ROLLBACK;
