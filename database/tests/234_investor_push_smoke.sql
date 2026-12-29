BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u uuid; other uuid; n uuid; c record; token text:=repeat('t',40); result jsonb;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Push','active','pending');
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(other,left(uuidv7()::text,30),'Test','Other','active','pending');
 PERFORM investor_push_register(u,token,'android');
 PERFORM investor_push_register(u,token,'android');
 IF (SELECT count(*) FROM external_notification_consent_events WHERE user_id=u)<>1 THEN RAISE EXCEPTION 'consent not recorded once'; END IF;
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(u,'in_app','kyc.approved','{"reason":"private"}',uuidv7()::text,'delivered',clock_timestamp()) RETURNING id INTO n;
 SELECT * INTO c FROM push_claim(10,30) q WHERE q.notification_id=n;
 IF c.token IS DISTINCT FROM token OR c.template_code<>'kyc.approved' OR c.record_id IS NOT NULL THEN RAISE EXCEPTION 'claim wrong'; END IF;
 IF EXISTS(SELECT 1 FROM push_claim(10,30) q WHERE q.notification_id=n) THEN RAISE EXCEPTION 'leased twice'; END IF;
 IF push_finish(c.id,uuidv7(),'sent') THEN RAISE EXCEPTION 'foreign lease accepted'; END IF;
 IF NOT push_finish(c.id,c.lease_token,'invalid_token') THEN RAISE EXCEPTION 'finish refused'; END IF;
 IF NOT EXISTS(SELECT 1 FROM push_devices x WHERE x.token=c.token AND revoked_at IS NOT NULL) THEN RAISE EXCEPTION 'dead token kept'; END IF;
 -- A switched-off group is not queued.
 PERFORM investor_push_register(u,token,'android');
 PERFORM investor_push_set_preferences(u,true,true,true,false);
 INSERT INTO notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(u,'in_app','withdrawal.paid','{}',uuidv7()::text,'delivered',clock_timestamp()) RETURNING id INTO n;
 PERFORM * FROM push_claim(10,30);
 IF EXISTS(SELECT 1 FROM push_deliveries WHERE notification_id=n) THEN RAISE EXCEPTION 'muted group queued'; END IF;
 -- The token follows the device; the new owner gets nothing of the old one.
 PERFORM investor_push_register(other,token,'android');
 IF EXISTS(SELECT 1 FROM push_claim(10,30) q WHERE q.token=c.token) THEN RAISE EXCEPTION 'notice crossed accounts'; END IF;
 PERFORM investor_push_remove(u,token);
 IF NOT EXISTS(SELECT 1 FROM push_devices x WHERE x.token=c.token AND user_id=other AND revoked_at IS NULL) THEN RAISE EXCEPTION 'removed by non-owner'; END IF;
 result:=investor_inbox(u,NULL,false);
 IF result::text LIKE '%private%' OR result::text LIKE '%record_id%' THEN RAISE EXCEPTION 'inbox leaked'; END IF;
END $$;
ROLLBACK;
