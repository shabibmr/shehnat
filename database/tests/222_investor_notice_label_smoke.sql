BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u uuid; p uuid; secret uuid; known uuid; result jsonb; known_row jsonb; secret_row jsonb;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Notice','active','pending') RETURNING id INTO p;
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(u,'in_app','synthetic','{"secret":"not exposed","reason":"private"}',uuidv7()::text,'delivered',now()) RETURNING id INTO secret;
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(u,'in_app','kyc.approved','{"entityId":"01900000-0000-7000-8000-000000000099"}',uuidv7()::text,'delivered',now()) RETURNING id INTO known;
 result:=public.investor_inbox(u,NULL,false);
 SELECT x INTO known_row FROM jsonb_array_elements(result->'items') x WHERE x->>'id'=known::text;
 SELECT x INTO secret_row FROM jsonb_array_elements(result->'items') x WHERE x->>'id'=secret::text;
 IF result->>'unreadCount'<>'2' OR known_row->>'notice'<>'kyc.approved' THEN RAISE EXCEPTION 'known notice not labeled'; END IF;
 IF secret_row->>'notice'<>'account_notice' OR secret_row::text LIKE '%synthetic%' THEN RAISE EXCEPTION 'unknown notice leaked its code'; END IF;
 IF known_row?'payload' OR known_row?'template_code' OR secret_row?'payload' OR secret_row?'template_code'
  OR result::text LIKE '%secret%' OR result::text LIKE '%entityId%' OR result::text LIKE '%private%' THEN
  RAISE EXCEPTION 'payload reached the inbox'; END IF;
END $$;
ROLLBACK;
