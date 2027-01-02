BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE owner_id uuid; other uuid; c jsonb; cur jsonb; usd uuid; denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES('owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO user_roles(user_id,role_id) SELECT owner_id,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO other;

 c:=country_save(owner_id,NULL,NULL,'ZZ','ZZZ','adw050 country','+999',true,'CI');
 c:=country_save(owner_id,(c->>'id')::uuid,1,'ZZ','ZZZ','adw050 renamed',NULL,false,'CI');
 IF c->>'version'<>'2' OR (c->>'is_active')::boolean THEN RAISE EXCEPTION 'country edit %',c; END IF;
 denied:=false; BEGIN PERFORM country_save(owner_id,(c->>'id')::uuid,1,'ZZ','ZZZ','adw050 renamed',NULL,true,'CI'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale country accepted'; END IF;
 denied:=false; BEGIN PERFORM country_save(owner_id,(c->>'id')::uuid,2,'ZY','ZZZ','adw050 renamed',NULL,true,'CI'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'country code changed'; END IF;
 denied:=false; BEGIN PERFORM country_save(owner_id,NULL,NULL,'ZX','ZXX',' ADW050 Renamed ',NULL,true,'CI'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate country name'; END IF;
 IF NOT country_read(owner_id)->'items' @> jsonb_build_array(jsonb_build_object('iso2','ZZ','restrictions','[]'::jsonb)) THEN RAISE EXCEPTION 'country read'; END IF;

 cur:=currency_save(owner_id,NULL,NULL,'ZZZ','adw051 currency','',0,true,'CI');
 IF cur->>'symbol' IS NOT NULL THEN RAISE EXCEPTION 'blank symbol kept'; END IF;
 PERFORM currency_save(owner_id,(cur->>'id')::uuid,1,'ZZZ','adw051 currency','Z',3,false,'CI');
 SELECT id INTO usd FROM currencies WHERE code='USD';
 denied:=false; BEGIN PERFORM currency_save(owner_id,usd,1,'USD','US Dollar','$',2,false,'CI'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'USD deactivated'; END IF;

 denied:=false; BEGIN PERFORM country_read(other); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner read countries'; END IF;
 denied:=false; BEGIN PERFORM currency_save(other,NULL,NULL,'ZZY','no','',2,true,'CI'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner saved currency'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=owner_id AND action IN ('master.country.save','master.currency.save'))<>4 THEN RAISE EXCEPTION 'audit missing'; END IF;
END $$;
ROLLBACK;
DO $$ BEGIN
 IF (SELECT count(*) FROM public.countries WHERE iso2 IN ('ZA','ZM','ZW'))<>3 OR (SELECT count(*) FROM public.countries)<249 OR NOT EXISTS(SELECT 1 FROM public.countries WHERE iso2='SA' AND iso3='SAU') THEN RAISE EXCEPTION 'ISO country seed incomplete'; END IF;
END $$;
