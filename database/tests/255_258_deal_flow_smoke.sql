BEGIN;
-- The full flow is covered by production/backend/tests/restricted-deal-flow.test.mjs.
-- This guards who may call what, which that test cannot see.
DO $$
DECLARE f text; reviewer uuid:=uuidv7();
BEGIN
 FOREACH f IN ARRAY ARRAY['payout_read(uuid,uuid)','payout_propose(uuid,uuid,integer)','payout_decide(uuid,uuid,uuid,text,text,text)','payout_pay(uuid,uuid,uuid)','staff_deal(uuid,uuid)','staff_escrow_statement(uuid,uuid,uuid,integer)'] LOOP
  IF NOT has_function_privilege('shehnat_api_staff_review','public.'||f,'EXECUTE') THEN RAISE EXCEPTION 'runtime cannot call %',f; END IF;
 END LOOP;
 FOREACH f IN ARRAY ARRAY['listing_collect_broker_contribution(uuid,uuid)','shipment_open_when_funded(uuid)','shipment_open_trigger()','payout_source(uuid)','payout_blockers(uuid,uuid,jsonb)','check_v11_execution_commit()','assert_v11_execution_records(public.settlement_v11_execution_receipts)'] LOOP
  IF has_function_privilege('shehnat_api_trade','public.'||f,'EXECUTE') OR has_function_privilege('shehnat_api_staff_review','public.'||f,'EXECUTE') THEN RAISE EXCEPTION 'runtime can call the internal %',f; END IF;
 END LOOP;
 -- Money stays off until the owner switches it on.
 IF EXISTS(SELECT 1 FROM public.system_settings WHERE key IN ('finance.internal_funding_enabled','trade.shipment_execution_enabled','finance.sale_receipts_enabled','finance.v11_general_settlement_approval_enabled','finance.v11_general_settlement_execution_enabled') AND value<>'false'::jsonb)
  THEN RAISE EXCEPTION 'a money switch is on by default'; END IF;
 INSERT INTO public.users(id,email,password_hash,account_type,status) VALUES(reviewer,reviewer||'@smoke.test','x','staff','active');
 INSERT INTO public.user_roles(user_id,role_id) SELECT reviewer,id FROM public.roles WHERE code='reviewer';
 BEGIN PERFORM public.staff_shipments(reviewer,NULL,50,NULL,NULL,NULL,false); RAISE EXCEPTION 'reviewer lists every shipment' USING ERRCODE='P0001';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.payout_read(reviewer,uuidv7()); RAISE EXCEPTION 'reviewer reads a payout' USING ERRCODE='P0001';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
ROLLBACK;
