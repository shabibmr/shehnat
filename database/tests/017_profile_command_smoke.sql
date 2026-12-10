BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; uid uuid; pid uuid; ver integer; denied boolean:=false; sub text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://profile-test.invalid/',sub,sub||'@example.invalid','Test','Customer');
 uid:=(x->>'userId')::uuid;pid:=(x->>'partyId')::uuid;
 SELECT version INTO ver FROM parties WHERE id=pid;
 x:=iam_update_own_display_name(uid,ver,'Updated');
 IF x->>'display_name' IS DISTINCT FROM 'Updated' OR (x->>'version')::integer<>ver+1 THEN RAISE EXCEPTION 'profile result mismatch'; END IF;
 BEGIN PERFORM iam_update_own_display_name(uid,ver,'Stale'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale profile accepted'; END IF;
 denied:=false;
 BEGIN PERFORM iam_update_own_display_name(uuidv7(),ver+1,'Forbidden'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 IF has_function_privilege('shehnat_financial_read','public.approval_assign_request(uuid,uuid,integer,text,uuid,text)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.iam_update_own_display_name(uuid,integer,text)','EXECUTE') THEN RAISE EXCEPTION 'financial role has unrelated command privilege'; END IF;
END $$;
ROLLBACK;
