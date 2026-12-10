BEGIN;
DO $$
DECLARE u uuid; p uuid; a uuid; av uuid; blocked boolean:=false;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES ('hardening-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 INSERT INTO applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),p,'identity_kyc','draft') RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a,1,decode('ab','hex'),'test',u,repeat('a',64)) RETURNING id INTO av;
 BEGIN UPDATE application_versions SET revision=2 WHERE id=av; EXCEPTION WHEN raise_exception THEN blocked:=true; END;
 IF NOT blocked THEN RAISE EXCEPTION 'immutable snapshot guard missing'; END IF;
END $$;
ROLLBACK;
