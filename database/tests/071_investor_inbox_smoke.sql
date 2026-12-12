BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u uuid; other uuid; p uuid; q uuid; a uuid; b uuid; pending uuid; mail uuid; result jsonb; first_read text; denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Inbox','active','pending') RETURNING id INTO p;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(other,left(uuidv7()::text,30),'Test','Other','active','pending') RETURNING id INTO q;
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at) VALUES(u,'in_app','synthetic','{"secret":"not exposed"}',uuidv7()::text,'delivered',now()) RETURNING id INTO a;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(other,'in_app','synthetic',uuidv7()::text,'delivered',now()) RETURNING id INTO b;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key) VALUES(u,'in_app','synthetic',uuidv7()::text) RETURNING id INTO pending;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(u,'email','synthetic',uuidv7()::text,'delivered',now()) RETURNING id INTO mail;
 result:=public.investor_inbox(u,NULL,false);
 IF result->>'unreadCount'<>'1' OR jsonb_array_length(result->'items')<>1 OR result->'items'->0->>'id'<>a::text OR result->'items'->0?'payload' THEN RAISE EXCEPTION 'inbox ownership/channel/payload failed'; END IF;
 denied:=false; BEGIN PERFORM public.investor_notification_read(u,b); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'foreign read accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_notification_read(u,pending); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'pending read accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_notification_read(u,mail); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'external read accepted'; END IF;
 first_read:=public.investor_notification_read(u,a)->>'readAt';
 IF public.investor_notification_read(u,a)->>'readAt' IS DISTINCT FROM first_read THEN RAISE EXCEPTION 'read replay changed'; END IF;
 IF public.investor_inbox(u,NULL,true)->>'unreadCount'<>'0' OR jsonb_array_length(public.investor_inbox(u,NULL,true)->'items')<>0 THEN RAISE EXCEPTION 'unread filter failed'; END IF;
 IF has_table_privilege('shehnat_api_trade','public.notifications','INSERT,UPDATE,DELETE,TRUNCATE') THEN RAISE EXCEPTION 'direct notification write granted'; END IF;
END $$;
ROLLBACK;
