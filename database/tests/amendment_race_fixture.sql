BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE TABLE public.ci_amendment_race_fixture(listing_id uuid,shipment_id uuid,manager_id uuid,reviewer_id uuid,investor_id uuid,first_change uuid,second_change uuid,first_step uuid,second_step uuid,evidence_id uuid,baseline bigint);
REVOKE ALL ON public.ci_amendment_race_fixture FROM PUBLIC;
DO $fixture$
DECLARE lid uuid; sh uuid; manager_id uuid; reviewer uuid; investor uuid; a uuid; b uuid; step_a uuid; step_b uuid; doc uuid; cash bigint; result jsonb;
BEGIN
 -- Existing disposable BE-19 race leaves a funded, activated shipment with all steps pending.
 SELECT o.listing_id,e.shipment_id,e.created_by,o.requested_by INTO STRICT lid,sh,manager_id,reviewer FROM expense_overrun_requests o JOIN shipment_expenses e ON e.id=o.expense_id WHERE e.description IN ('Race overrun A','Race overrun B') AND o.status='executed';
 SELECT p.user_id INTO investor FROM contributions c JOIN parties p ON p.id=c.party_id WHERE c.listing_id=lid AND c.source='investor' ORDER BY c.id LIMIT 1;
 SELECT id INTO step_a FROM shipment_steps WHERE shipment_id=sh AND sequence_no=1;
 SELECT id INTO step_b FROM shipment_steps WHERE shipment_id=sh AND sequence_no=2;
 result:=sale_evidence_upload(manager_id,sh,'amendment_evidence','race.pdf','application/pdf',10,repeat('a',64),replace(uuidv7()::text,'-','')||replace(uuidv7()::text,'-',''),'test'); doc:=(result->>'documentVersionId')::uuid;
 result:=amendment_propose(manager_id,sh,step_a,0,1,'duration','2','Race A',doc,'amendment-race-a'); a:=(result->>'id')::uuid;
 result:=amendment_propose(manager_id,sh,step_b,0,1,'duration','3','Race B',doc,'amendment-race-b'); b:=(result->>'id')::uuid;
 SELECT lb.balance_cents INTO cash FROM ledger_balances lb JOIN ledger_accounts la ON la.id=lb.account_id WHERE la.listing_id=lid AND la.kind='escrow';
 INSERT INTO ci_amendment_race_fixture VALUES(lid,sh,manager_id,reviewer,investor,a,b,step_a,step_b,doc,cash);
END $fixture$;
COMMIT;
