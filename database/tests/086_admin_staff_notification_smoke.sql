BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE a uuid; b uuid; customer uuid; own_notice uuid; foreign_notice uuid; customer_notice uuid; x jsonb; y jsonb; z jsonb; i integer;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO a;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO b;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer;
 FOR i IN 1..51 LOOP
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(a,'in_app','synthetic',jsonb_build_object('private','hidden'),uuidv7()::text,'delivered',now()) RETURNING id INTO own_notice;
 END LOOP;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(b,'in_app','synthetic',uuidv7()::text,'delivered',now()) RETURNING id INTO foreign_notice;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(customer,'in_app','synthetic.customer',uuidv7()::text,'delivered',now()) RETURNING id INTO customer_notice;
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(a,'email','synthetic',uuidv7()::text,'delivered',now());
 INSERT INTO notifications(recipient_user_id,channel,template_code,dedupe_key,status) VALUES(a,'in_app','synthetic',uuidv7()::text,'pending');
 x:=staff_notification_inbox(a,NULL,false);
 IF jsonb_array_length(x->'items')<>50 OR x->>'unreadCount'<>'51' THEN RAISE EXCEPTION 'first page mismatch'; END IF;
 y:=staff_notification_inbox(a,(x->>'nextCursor')::uuid,false);
 IF jsonb_array_length(y->'items')<>1 OR y->'nextCursor' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'second page mismatch'; END IF;
 IF (SELECT count(DISTINCT e->>'id') FROM jsonb_array_elements((x->'items')||(y->'items')) e)<>51 THEN RAISE EXCEPTION 'duplicate or missing notifications'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements((x->'items')||(y->'items')) e WHERE e ? 'payload' OR e ? 'template_code' OR e->>'id' IN (foreign_notice::text,customer_notice::text)) THEN RAISE EXCEPTION 'notification leak'; END IF;
 x:=staff_notification_read(a,own_notice); y:=staff_notification_read(a,own_notice);
 IF x IS DISTINCT FROM y OR x->>'readAt' IS NULL THEN RAISE EXCEPTION 'read marker not idempotent'; END IF;
 z:=staff_notification_inbox(a,NULL,true);
 IF z->>'unreadCount'<>'50' OR jsonb_array_length(z->'items')<>50 OR EXISTS(SELECT 1 FROM jsonb_array_elements(z->'items') e WHERE e->>'id'=own_notice::text) THEN RAISE EXCEPTION 'unread filter mismatch'; END IF;
 BEGIN PERFORM staff_notification_read(a,foreign_notice); RAISE EXCEPTION 'foreign read accepted'; EXCEPTION WHEN no_data_found THEN NULL; END;
 BEGIN PERFORM staff_notification_read(a,customer_notice); RAISE EXCEPTION 'staff marked customer notification'; EXCEPTION WHEN no_data_found THEN NULL; END;
 BEGIN PERFORM staff_notification_read(customer,customer_notice); RAISE EXCEPTION 'customer used staff read command'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF EXISTS(SELECT 1 FROM notifications WHERE id IN (foreign_notice,customer_notice) AND read_at IS NOT NULL) THEN RAISE EXCEPTION 'foreign read marker changed'; END IF;
 BEGIN PERFORM staff_notification_inbox(customer,NULL,false); RAISE EXCEPTION 'customer access'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_notification_inbox(uuid,uuid,boolean)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.staff_notification_read(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'unexpected customer adapter grant'; END IF;
 UPDATE users SET status='suspended' WHERE id=a;
 BEGIN PERFORM staff_notification_read(a,own_notice); RAISE EXCEPTION 'suspended access'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
ROLLBACK;
