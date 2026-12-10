BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; d jsonb; uid uuid; pid uuid; lid uuid; staffid uuid; denied boolean; sub text:=uuidv7()::text;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.trade_create_listing_draft(uuid)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.trade_create_listing_draft(uuid)','EXECUTE') THEN RAISE EXCEPTION 'unexpected financial role grant'; END IF;
 denied:=false;
 BEGIN PERFORM trade_create_listing_draft(uuidv7()); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 x:=iam_register_customer('https://listing-draft-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 denied:=false;
 BEGIN PERFORM trade_create_listing_draft(uid); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unapproved manager accepted'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staffid;
 UPDATE parties SET kyc_status='approved', date_of_birth=(current_date-interval '30 years')::date, nationality_id=(SELECT id FROM countries WHERE iso2='IN'), residence_country_id=(SELECT id FROM countries WHERE iso2='AE'), kyc_verified_at=now() WHERE id=pid;
 INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES(pid,'Synthetic manager',1000000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',staffid,now());
 d:=trade_create_listing_draft(uid); lid:=(d->>'id')::uuid;
 IF d->>'status' IS DISTINCT FROM 'draft' OR d->>'version' IS DISTINCT FROM '1' OR NOT EXISTS(SELECT 1 FROM listings WHERE id=lid AND manager_party_id=pid AND created_by=uid AND current_revision=0) THEN RAISE EXCEPTION 'draft mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=uid AND entity_id=lid AND action='listing.create')<>1 THEN RAISE EXCEPTION 'audit mismatch'; END IF;
 INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(pid,'listing_block','Synthetic restriction',now(),staffid);
 denied:=false;
 BEGIN PERFORM trade_create_listing_draft(uid); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'restricted manager accepted'; END IF;
 IF (SELECT count(*) FROM listings WHERE manager_party_id=pid)<>1 THEN RAISE EXCEPTION 'unexpected extra draft'; END IF;
END $$;
ROLLBACK;
