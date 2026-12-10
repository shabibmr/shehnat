-- Execute after migrations and seeds on disposable DB. Rolls back fixtures.
BEGIN;
DO $$
DECLARE u uuid; p uuid; staff uuid; a uuid; av uuid; n integer;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE' AND table_name IN ('users','roles','permissions','role_permissions','user_roles','countries','product_categories','expense_categories','system_settings','financial_rule_versions','parties','party_addresses','party_contacts','party_bank_accounts','party_roles','manager_profiles','party_restrictions','applications','application_versions','compliance_checks','country_restrictions');
 IF n<>21 THEN RAISE EXCEPTION 'expected 21 tables, got %',n; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES ('test-'||uuidv7()||'@example.invalid','test-only','customer','active') RETURNING id INTO u;
 IF substring(u::text,15,1)<>'7' THEN RAISE EXCEPTION 'not UUID v7'; END IF;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES (u,u::text::varchar(30),'Test','Test','active','not_submitted') RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status) VALUES (p,'investor','pending'),(p,'manager','pending');
 BEGIN
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES (u,'duplicate-test','Test','Test','active','not_submitted');
 RAISE EXCEPTION 'duplicate party accepted';
 EXCEPTION WHEN unique_violation THEN NULL; END;
 INSERT INTO users(email,password_hash,account_type,status) VALUES ('staff-'||uuidv7()||'@example.invalid','test-only','staff','active') RETURNING id INTO staff;
 BEGIN
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES (staff,'staff-test','Test','Test','active','not_submitted');
 RAISE EXCEPTION 'staff party accepted';
 EXCEPTION WHEN foreign_key_violation THEN NULL; END;
 INSERT INTO applications(application_number,party_id,application_type,status) VALUES ('test-'||left(uuidv7()::text,20),p,'identity_kyc','draft') RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES (a,1,decode('ab','hex'),'test',u,repeat('a',64)) RETURNING id INTO av;
 BEGIN
 UPDATE application_versions SET revision=2 WHERE id=av;
 RAISE EXCEPTION 'snapshot mutation accepted' USING ERRCODE='XX000';
 EXCEPTION WHEN raise_exception THEN NULL; END;
END $$;
ROLLBACK;
