BEGIN;
-- Fixtures skip foreign keys and business triggers; only the copy trigger is under test.
SET LOCAL session_replication_role=replica;
DO $$
DECLARE broker uuid:=uuidv7(); investor uuid:=uuidv7(); refunded uuid:=uuidv7(); outsider uuid:=uuidv7();
 listing uuid:=uuidv7(); version uuid:=uuidv7(); shipment uuid:=uuidv7(); history uuid:=uuidv7(); u uuid; party uuid; c uuid;
 body jsonb;
BEGIN
 FOREACH u IN ARRAY ARRAY[broker,investor,refunded,outsider] LOOP
  INSERT INTO public.users(id,email,password_hash,account_type,status) VALUES(u,u::text||'@smoke.test','x','customer','active');
  INSERT INTO public.parties(id,user_id,party_number,first_name,display_name,status,kyc_status)
   VALUES(u,u,right(u::text,12),'Smoke','Smoke','active','pending');
 END LOOP;
 INSERT INTO public.listings(id,listing_number,manager_party_id,created_by) VALUES(listing,'SMOKE-235',broker,broker);
 INSERT INTO public.listing_versions(id,listing_id,revision,name,category_id,origin_country_id,destination_country_id,
  manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,
  financial_rule_version_id,terms_snapshot,created_by)
  VALUES(version,listing,1,'Smoke',uuidv7(),uuidv7(),uuidv7(),20,40,100,100000,100000,30,uuidv7(),'{}',broker);
 INSERT INTO public.shipments(id,listing_version_id,shipment_number,name,expected_goods_cost_cents,expected_sale_cents)
  VALUES(shipment,version,1,'Smoke',100,100);
 INSERT INTO public.shipment_execution_history(id,shipment_id,actor_id,action,version) VALUES(history,shipment,broker,'start',1);
 -- The investor added money twice; the broker also holds some; one contribution was refunded.
 FOREACH party IN ARRAY ARRAY[investor,investor,broker,refunded] LOOP
  c:=uuidv7();
  INSERT INTO public.contributions(id,listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by)
   VALUES(c,listing,version,'investor',party,uuidv7(),100,uuidv7(),party);
  IF party=refunded THEN
   INSERT INTO public.contribution_refunds(contribution_id,listing_id,amount_cents,ledger_transaction_id,reason,created_by)
    VALUES(c,listing,100,uuidv7(),'smoke',broker);
  END IF;
 END LOOP;
 SET LOCAL session_replication_role=origin;
 body:=jsonb_build_object('entityId',history,'eventId',uuidv7(),'version',1);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(broker,'in_app','shipment.start',body,'outbox-domain:'||(body->>'eventId'),'delivered',clock_timestamp());
 IF (SELECT array_agg(recipient_user_id ORDER BY recipient_user_id) FROM public.notifications WHERE payload=body)
  IS DISTINCT FROM (SELECT array_agg(x ORDER BY x) FROM unnest(ARRAY[broker,investor]) AS x)
  THEN RAISE EXCEPTION 'wrong shipment notice recipients'; END IF;
END $$;
ROLLBACK;
