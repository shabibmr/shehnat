BEGIN;
DO $$
DECLARE owner_id uuid; other_id uuid; job uuid; k uuid:=uuidv7(); m jsonb; r jsonb; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO other_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.user_roles(user_id,role_id) SELECT other_id,id FROM public.roles WHERE code='owner';
 m:=public.enqueue_treasury_export(owner_id,k,'2000-01-01','2000-01-02',NULL);
 job:=(m->>'id')::uuid;
 IF m->>'state'<>'queued' OR public.enqueue_treasury_export(owner_id,k,'2000-01-01','2000-01-02',NULL)->>'id' IS DISTINCT FROM job::text THEN RAISE EXCEPTION 'enqueue replay mismatch'; END IF;
 denied:=false; BEGIN PERFORM public.enqueue_treasury_export(owner_id,k,'2000-01-01','2000-01-03',NULL); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'different filter replay accepted'; END IF;
 denied:=false; BEGIN PERFORM public.read_treasury_export_job(other_id,job,false); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross-requester status leak'; END IF;
 denied:=false; BEGIN PERFORM public.read_treasury_export_job(owner_id,job,true); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'queued result exposed'; END IF;
 r:=public.process_next_treasury_export();
 IF r->>'id' IS DISTINCT FROM job::text OR r->>'state' IS DISTINCT FROM 'ready' THEN RAISE EXCEPTION 'export generation mismatch'; END IF;
 r:=public.read_treasury_export_job(owner_id,job,true);
 IF jsonb_typeof(r->'items') IS DISTINCT FROM 'array' OR r->>'asOf' IS NULL THEN RAISE EXCEPTION 'invalid export result'; END IF;
 m:=public.enqueue_treasury_export(owner_id,uuidv7(),'2000-01-01','2000-01-02',NULL);
 IF public.cancel_treasury_export_job(owner_id,(m->>'id')::uuid)->>'state' IS DISTINCT FROM 'cancelled' THEN RAISE EXCEPTION 'cancel failed'; END IF;
 UPDATE public.users SET status='suspended' WHERE id=owner_id;
 denied:=false; BEGIN PERFORM public.read_treasury_export_job(owner_id,job,true); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'revoked requester downloaded result'; END IF;
END $$;
ROLLBACK;
