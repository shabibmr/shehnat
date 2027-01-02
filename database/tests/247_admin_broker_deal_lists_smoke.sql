BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; x jsonb; denied boolean; f text;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';

 -- Each list runs, and an unknown broker gives an empty last page.
 x:=public.owner_broker_opportunities(own,NULL,50,uuidv7(),NULL,NULL,NULL,NULL,NULL,NULL);
 IF x<>'{"items":[],"hasMore":false,"nextCursor":null}'::jsonb THEN RAISE EXCEPTION 'empty opportunities mismatch: %',x; END IF;
 x:=public.owner_broker_active_deals(own,NULL,50,uuidv7(),NULL,'partial');
 IF jsonb_array_length(x->'items')<>0 THEN RAISE EXCEPTION 'empty deals mismatch'; END IF;
 x:=public.owner_broker_shipments(own,NULL,50,uuidv7(),NULL,3,true);
 IF jsonb_array_length(x->'items')<>0 THEN RAISE EXCEPTION 'empty shipments mismatch'; END IF;

 denied:=false;
 BEGIN PERFORM public.owner_broker_opportunities(reviewer,NULL,50,NULL,NULL,NULL,NULL,NULL,NULL,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer read opportunities'; END IF;
 denied:=false;
 BEGIN PERFORM public.owner_broker_active_deals(reviewer,NULL,50,NULL,NULL,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer read deals'; END IF;
 denied:=false;
 BEGIN PERFORM public.owner_broker_shipments(reviewer,NULL,50,NULL,NULL,NULL,false); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer read shipments'; END IF;
 denied:=false;
 BEGIN PERFORM public.owner_broker_shipments(own,NULL,101,NULL,NULL,NULL,false); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'page size accepted'; END IF;

 FOREACH f IN ARRAY ARRAY[
  'public.owner_broker_opportunities(uuid,uuid,integer,uuid,text,text,uuid,uuid,uuid,text)',
  'public.owner_broker_active_deals(uuid,uuid,integer,uuid,text,text)',
  'public.owner_broker_shipments(uuid,uuid,integer,uuid,text,integer,boolean)'] LOOP
  IF has_function_privilege('shehnat_api_onboarding',f,'EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'wrong grant on %',f; END IF;
 END LOOP;
 FOREACH f IN ARRAY ARRAY[
  'public.staff_listing_openable(uuid,uuid)','public.broker_list_guard(uuid,integer,text)',
  'public.broker_name_matches(uuid,text)','public.broker_list_page(jsonb,integer)'] LOOP
  IF has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'helper is callable: %',f; END IF;
 END LOOP;
END $$;
ROLLBACK;
