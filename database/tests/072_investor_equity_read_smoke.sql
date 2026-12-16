BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE owner_id uuid; u uuid; p uuid; c uuid; denied boolean; result jsonb;
BEGIN
 SELECT id INTO c FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(u,left(uuidv7()::text,30),'Test','Equity','1990-01-01',c,c,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',owner_id,now());
 IF public.investor_equity_eligible(u) THEN RAISE EXCEPTION 'nonshareholder eligible'; END IF;
 denied:=false; BEGIN PERFORM public.investor_equity_statement(u,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized statement'; END IF;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'shareholder','active',owner_id,now());
 IF NOT public.investor_equity_eligible(u) THEN RAISE EXCEPTION 'shareholder denied'; END IF;
 result:=public.investor_equity_statement(u,NULL);
 IF result->>'financialExecutionEnabled'<>'false' OR jsonb_array_length(result->'items')<>0 THEN RAISE EXCEPTION 'unexpected statement'; END IF;
 UPDATE party_roles SET status='suspended' WHERE party_id=p AND role_code='shareholder';
 IF public.investor_equity_eligible(u) THEN RAISE EXCEPTION 'suspended shareholder eligible'; END IF;
 denied:=false; BEGIN PERFORM public.investor_equity_statement(u,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended statement allowed'; END IF;
END $$;
ROLLBACK;
