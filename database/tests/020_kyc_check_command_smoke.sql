BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.kyc_record_check(uuid,uuid,integer,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.kyc_record_check(uuid,uuid,integer,text,text,text)','EXECUTE') THEN RAISE EXCEPTION 'financial role has compliance check privilege'; END IF;
 BEGIN PERFORM public.kyc_record_check(uuidv7(),uuidv7(),1,'identity','pass','Synthetic check'); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown review accepted'; END IF;
 denied:=false;
 BEGIN PERFORM public.kyc_record_check(uuidv7(),uuidv7(),1,'unknown','pass','Synthetic check'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid check type accepted'; END IF;
END $$;
ROLLBACK;
