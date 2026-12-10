BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE denied boolean; x jsonb; uid uuid; pid uuid; appid uuid; docid uuid; country uuid; snap bytea:=decode(repeat('ab',28),'hex'); h text:=encode(sha256(decode(repeat('ab',28),'hex')),'hex'); sub text:=uuidv7()::text;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.manager_submit_registration(uuid,uuid,integer,uuid,uuid,boolean,bytea,text,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.manager_submit_registration(uuid,uuid,integer,uuid,uuid,boolean,bytea,text,text)','EXECUTE') THEN RAISE EXCEPTION 'unexpected manager submission grant'; END IF;
 denied:=false;
 BEGIN PERFORM manager_submit_registration(uuidv7(),uuidv7(),1,uuidv7(),uuidv7(),true,snap,'test',h); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 x:=iam_register_customer('https://manager-submit-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 SELECT id INTO STRICT country FROM countries WHERE is_active ORDER BY id LIMIT 1;
 INSERT INTO applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),pid,'manager_registration','draft') RETURNING id INTO appid;
 denied:=false;
 BEGIN PERFORM manager_submit_registration(uid,appid,2,country,uuidv7(),true,snap,'test',h); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale version accepted'; END IF;
 denied:=false;
 BEGIN PERFORM manager_submit_registration(uid,appid,1,country,uuidv7(),true,snap,'test',h); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unapproved KYC accepted'; END IF;
 IF EXISTS(SELECT 1 FROM application_versions WHERE application_id=appid) THEN RAISE EXCEPTION 'failed submission created revision'; END IF;
END $$;
ROLLBACK;
