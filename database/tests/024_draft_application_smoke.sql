BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; a jsonb; uid uuid; pid uuid; aid uuid; sub text:=uuidv7()::text; denied boolean;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.iam_create_draft_application(uuid,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.iam_create_draft_application(uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'unexpected financial role grant'; END IF;
 denied:=false;
 BEGIN PERFORM iam_create_draft_application(uuidv7(),'identity_kyc'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 x:=iam_register_customer('https://draft-test.invalid/',sub,sub||'@example.invalid','Test','Customer');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 a:=iam_create_draft_application(uid,'identity_kyc'); aid:=(a->>'id')::uuid;
 IF a->>'status' IS DISTINCT FROM 'draft' OR a->>'version' IS DISTINCT FROM '1' OR NOT EXISTS(SELECT 1 FROM applications WHERE id=aid AND party_id=pid AND application_type='identity_kyc' AND current_revision=0) THEN RAISE EXCEPTION 'draft mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=uid AND entity_id=aid AND action='application.create')<>1 THEN RAISE EXCEPTION 'audit mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM iam_create_draft_application(uid,'identity_kyc'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate draft accepted'; END IF;
 denied:=false;
 BEGIN PERFORM iam_create_draft_application(uid,'invalid'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid type accepted'; END IF;
 UPDATE users SET status='suspended' WHERE id=uid;
 denied:=false;
 BEGIN PERFORM iam_create_draft_application(uid,'manager_registration'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended actor accepted'; END IF;
END $$;
ROLLBACK;
