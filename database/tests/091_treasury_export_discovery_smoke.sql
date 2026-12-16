BEGIN;
DO $$
DECLARE u uuid; other_id uuid; a uuid; b uuid; m jsonb; denied boolean:=false;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO u;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO other_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT u,id FROM public.roles WHERE code='owner';
 INSERT INTO public.user_roles(user_id,role_id) SELECT other_id,id FROM public.roles WHERE code='owner';
 a:=(public.enqueue_treasury_export(u,uuidv7(),'2000-01-01','2000-01-02',NULL)->>'id')::uuid;
 b:=(public.enqueue_treasury_export(u,uuidv7(),'2000-01-01','2000-01-02',NULL)->>'id')::uuid;
 PERFORM public.enqueue_treasury_export(other_id,uuidv7(),'2000-01-01','2000-01-02',NULL);
 m:=public.list_treasury_export_jobs(u,NULL,1,'queued');
 IF jsonb_array_length(m->'items')<>1 OR m->>'nextBefore' IS NULL OR (m->'items'->0) ? 'result' THEN RAISE EXCEPTION 'invalid discovery page'; END IF;
 m:=public.list_treasury_export_jobs(u,(m->>'nextBefore')::uuid,1,'queued');
 IF jsonb_array_length(m->'items')<>1 OR m->>'nextBefore' IS NOT NULL OR (m->'items'->0->>'id')::uuid NOT IN (a,b) THEN RAISE EXCEPTION 'invalid continuation'; END IF;
 UPDATE public.users SET status='suspended' WHERE id=u;
 BEGIN PERFORM public.list_treasury_export_jobs(u,NULL,10,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'revoked actor discovered jobs'; END IF;
END $$;
ROLLBACK;
