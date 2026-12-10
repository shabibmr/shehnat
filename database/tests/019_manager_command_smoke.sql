BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.manager_decide_registration(uuid,uuid,integer,text,text,jsonb,bigint,boolean)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.manager_decide_registration(uuid,uuid,integer,text,text,jsonb,bigint,boolean)','EXECUTE') THEN RAISE EXCEPTION 'financial role has manager decision privilege'; END IF;
 BEGIN PERFORM public.manager_decide_registration(uuidv7(),uuidv7(),1,'approve',NULL,'{}'::jsonb,1,true); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown manager review accepted'; END IF;
END $$;
ROLLBACK;
