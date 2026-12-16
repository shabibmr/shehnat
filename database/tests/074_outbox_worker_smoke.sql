BEGIN;
DO $$
DECLARE target uuid; first_token uuid; second_token uuid; attempts integer; denied boolean:=false;
BEGIN
 IF has_function_privilege('shehnat_api_trade','public.outbox_claim(integer,integer)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.outbox_finish(uuid,uuid,boolean,text)','EXECUTE') OR has_function_privilege('shehnat_outbox_worker','public.outbox_claim(integer,integer)','EXECUTE') OR NOT has_function_privilege('shehnat_outbox_worker','public.outbox_claim_registration(integer)','EXECUTE') OR has_table_privilege('shehnat_outbox_worker','public.outbox_events','INSERT,UPDATE,DELETE,TRUNCATE,SELECT') THEN RAISE EXCEPTION 'incorrect worker ACL'; END IF;
 -- The generic claim regression is executed as the migration owner, never the worker login.
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('test_event','test',uuidv7(),uuidv7()::text,'2000-01-01'::timestamptz) RETURNING id INTO target;
 SELECT x.lease_token,x.attempt_count INTO first_token,attempts FROM public.outbox_claim(1,60) x WHERE x.id=target;
 IF first_token IS NULL OR attempts<>1 THEN RAISE EXCEPTION 'claim missing'; END IF;
 IF EXISTS(SELECT 1 FROM public.outbox_claim(50,60) x WHERE x.id=target) THEN RAISE EXCEPTION 'live lease reclaimed'; END IF;
 IF public.outbox_finish(target,uuidv7(),true,NULL) THEN RAISE EXCEPTION 'invalid token accepted'; END IF;
 -- Simulate elapsed time as migration owner; worker has no direct table privileges.
 UPDATE public.outbox_events SET lease_until=clock_timestamp()-interval '1 second' WHERE id=target;
 IF public.outbox_finish(target,first_token,true,NULL) THEN RAISE EXCEPTION 'expired completion accepted'; END IF;
 SELECT x.lease_token,x.attempt_count INTO second_token,attempts FROM public.outbox_claim(50,60) x WHERE x.id=target;
 IF second_token IS NULL OR second_token=first_token OR attempts<>2 THEN RAISE EXCEPTION 'lease recovery missing'; END IF;
 IF public.outbox_finish(target,first_token,true,NULL) THEN RAISE EXCEPTION 'old token accepted'; END IF;
 IF NOT public.outbox_finish(target,second_token,false,'handler_failed') THEN RAISE EXCEPTION 'retry finish rejected'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='failed' AND available_at>clock_timestamp() AND lease_token IS NULL) THEN RAISE EXCEPTION 'retry missing'; END IF;
 UPDATE public.outbox_events SET available_at=clock_timestamp()-interval '1 second',attempt_count=7 WHERE id=target;
 SELECT x.lease_token INTO second_token FROM public.outbox_claim(50,60) x WHERE x.id=target;
 IF second_token IS NULL THEN RAISE EXCEPTION 'dead letter claim missing'; END IF;
 IF NOT public.outbox_finish(target,second_token,false,'handler_failed') THEN RAISE EXCEPTION 'dead letter finish rejected'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='dead') THEN RAISE EXCEPTION 'dead letter missing'; END IF;
 BEGIN PERFORM public.outbox_claim(0,60); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid limit accepted'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('test_event','test',uuidv7(),uuidv7()::text,'2000-01-01'::timestamptz) RETURNING id INTO target;
 SELECT x.lease_token INTO first_token FROM public.outbox_claim(1,60) x WHERE x.id=target;
 IF first_token IS NULL THEN RAISE EXCEPTION 'publish claim missing'; END IF;
 IF NOT public.outbox_finish(target,first_token,true,NULL) THEN RAISE EXCEPTION 'publish finish rejected'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='published' AND published_at IS NOT NULL AND lease_token IS NULL) THEN RAISE EXCEPTION 'publish failed'; END IF;
 -- Exercise every real retry transition without wall-clock sleeps.
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('test_event','test',uuidv7(),uuidv7()::text,'1900-01-01') RETURNING id INTO target;
 FOR i IN 1..8 LOOP
  SELECT x.lease_token,x.attempt_count INTO first_token,attempts FROM public.outbox_claim(50,60) x WHERE x.id=target;
  IF first_token IS NULL OR attempts<>i THEN RAISE EXCEPTION 'retry attempt mismatch %',i; END IF;
  IF NOT public.outbox_finish(target,first_token,false,'handler_failed') THEN RAISE EXCEPTION 'retry completion rejected %',i; END IF;
  IF i<8 THEN
   IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='failed' AND lease_token IS NULL AND lease_until IS NULL AND published_at IS NULL AND available_at BETWEEN clock_timestamp()+make_interval(secs=>30*(1<<(i-1)))-interval '2 seconds' AND clock_timestamp()+make_interval(secs=>30*(1<<(i-1)))) THEN RAISE EXCEPTION 'exponential retry mismatch %',i; END IF;
   IF EXISTS(SELECT 1 FROM public.outbox_claim(50,60) x WHERE x.id=target) THEN RAISE EXCEPTION 'delayed retry claimed early'; END IF;
   UPDATE public.outbox_events SET available_at='1900-01-01' WHERE id=target;
  ELSE
   IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=target AND status='dead' AND attempt_count=8 AND lease_token IS NULL AND lease_until IS NULL AND published_at IS NULL) THEN RAISE EXCEPTION 'retry exhaustion mismatch'; END IF;
  END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.outbox_claim(50,60) x WHERE x.id=target) THEN RAISE EXCEPTION 'dead event reclaimed'; END IF;
END $$;
ROLLBACK;
