BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; uid uuid; pid uuid; denied boolean:=false; sub text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://registration-test.invalid/',sub,sub||'@example.invalid','Test','Customer');
 uid:=(x->>'userId')::uuid;pid:=(x->>'partyId')::uuid;
 IF NOT EXISTS(SELECT 1 FROM users u JOIN parties p ON p.user_id=u.id WHERE u.id=uid AND p.id=pid AND u.account_type='customer' AND p.kyc_status='not_submitted') THEN RAISE EXCEPTION 'registration mismatch'; END IF;
 IF (SELECT count(*) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id=uid AND r.code='customer')<>1 OR (SELECT count(*) FROM user_roles WHERE user_id=uid)<>1 THEN RAISE EXCEPTION 'registration role mismatch'; END IF;
 BEGIN PERFORM iam_register_customer('https://registration-test.invalid/',sub,sub||'@example.invalid','Test','Duplicate'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate identity accepted'; END IF;
 IF has_function_privilege('shehnat_financial_read','public.iam_register_customer(text,text,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.iam_register_customer(text,text,text,text,text)','EXECUTE') THEN RAISE EXCEPTION 'financial role has registration privilege'; END IF;
END $$;
ROLLBACK;
