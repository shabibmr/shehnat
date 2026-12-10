BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.kyc_upload_evidence(uuid,text,text,text,bigint,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text)','EXECUTE') THEN RAISE EXCEPTION 'unexpected KYC command grant'; END IF;
 BEGIN PERFORM public.kyc_upload_evidence(uuidv7(),'photo_id','test.pdf','application/pdf',10,repeat('a',64),'synthetic','test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown upload actor accepted'; END IF;
 denied:=false;
 BEGIN PERFORM public.kyc_submit_identity(uuidv7(),uuidv7(),1,(current_date-interval '25 years')::date,uuidv7(),uuidv7(),'test','test',ARRAY[uuidv7(),uuidv7()],true,decode(repeat('ab',28),'hex'),'test',repeat('a',64)); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown submission actor accepted'; END IF;
END $$;
ROLLBACK;
