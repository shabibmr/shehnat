BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; uid uuid; pid uuid; staffid uuid; denied boolean; sub text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://listing-unit-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staffid;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',staffid,now());
 INSERT INTO units(code,name,is_active) VALUES('adw052-on','adw052 crate',true),('adw052-off','adw052 sack',false);
 x:=trade_unit_options(uid);
 IF NOT x->'items' ? 'adw052 crate' OR x->'items' ? 'adw052 sack' THEN RAISE EXCEPTION 'options mismatch %',x; END IF;
 denied:=false; BEGIN PERFORM trade_unit_options(staffid); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff read broker options'; END IF;
END $$;
ROLLBACK;
