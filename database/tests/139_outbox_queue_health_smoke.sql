BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE k text:=uuidv7()::text; before_row jsonb; after_row jsonb; ready_id uuid; n timestamptz:=statement_timestamp();
BEGIN
 SELECT x INTO before_row FROM jsonb_array_elements(public.outbox_queue_health()->'families') x WHERE x->>'family'='domain';
 INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,status,attempt_count,available_at,created_at,lease_until,lease_token,published_at)
 VALUES
 ('withdrawal.pending','withdrawal',uuidv7(),k||':ready','pending',0,n-interval '1 hour',n-interval '2 hours',NULL,NULL,NULL),
 ('withdrawal.review','withdrawal',uuidv7(),k||':delayed','failed',1,n+interval '1 hour',n,NULL,NULL,NULL),
 ('withdrawal.approved','withdrawal',uuidv7(),k||':leased','processing',1,n,n,n+interval '1 hour',uuidv7(),NULL),
 ('withdrawal.rejected','withdrawal',uuidv7(),k||':exhausted','processing',8,n,n,n-interval '1 hour',uuidv7(),NULL),
 ('withdrawal.pending','withdrawal',uuidv7(),k||':expired','processing',2,n,n,n-interval '1 hour',uuidv7(),NULL),
 ('withdrawal.pending','withdrawal',uuidv7(),k||':dead','dead',8,n,n,NULL,NULL,NULL),
 ('withdrawal.pending','withdrawal',uuidv7(),k||':published','published',1,n,n,NULL,NULL,n);
 SELECT x INTO after_row FROM jsonb_array_elements(public.outbox_queue_health()->'families') x WHERE x->>'family'='domain';
 IF (after_row->>'backlog')::bigint-(before_row->>'backlog')::bigint<>5 OR (after_row->>'ready')::bigint-(before_row->>'ready')::bigint<>2 OR (after_row->>'delayed')::bigint-(before_row->>'delayed')::bigint<>1 OR (after_row->>'leased')::bigint-(before_row->>'leased')::bigint<>1 OR (after_row->>'exhausted')::bigint-(before_row->>'exhausted')::bigint<>1 OR (after_row->>'dead')::bigint-(before_row->>'dead')::bigint<>1 OR (after_row->>'oldestBacklogAgeMs')::numeric<7200000 THEN RAISE EXCEPTION 'queue aggregate mismatch'; END IF;
 IF public.outbox_queue_health()::text LIKE '%'||k||'%' THEN RAISE EXCEPTION 'queue identity leaked'; END IF;
 IF NOT has_function_privilege('shehnat_outbox_worker','public.outbox_queue_health()','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.outbox_queue_health()','EXECUTE') OR has_table_privilege('shehnat_outbox_worker','public.outbox_events','SELECT') THEN RAISE EXCEPTION 'queue privilege mismatch'; END IF;
END $$;
SET LOCAL ROLE shehnat_outbox_worker;
SELECT public.outbox_queue_health();
RESET ROLE;
ROLLBACK;
