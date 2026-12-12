BEGIN;
DO $$
DECLARE u uuid; other_u uuid; staff uuid; p uuid; a uuid; result jsonb; denied boolean:=false;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','customer','active') RETURNING id INTO u;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','customer','active') RETURNING id INTO other_u;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','staff','active') RETURNING id INTO staff;
 INSERT INTO public.parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,'T-'||left(replace(uuidv7()::text,'-',''),24),'Synthetic','Synthetic','active','not_submitted') RETURNING id INTO p;
 INSERT INTO public.applications(application_number,party_id,application_type,status) VALUES('T-'||left(replace(uuidv7()::text,'-',''),24),p,'identity_kyc','draft') RETURNING id INTO a;
 PERFORM public.add_own_application_comment(u,a,'participant message','comment-test-key','comment-test-request');
 INSERT INTO public.comments(application_id,author_id,visibility,body) VALUES(a,staff,'internal','internal note'),(a,staff,'participant','staff participant message');
 result:=public.list_own_application_comments(u,a,NULL,1);
 IF jsonb_array_length(result->'items')<>1 OR result->>'nextBefore' IS NULL THEN RAISE EXCEPTION 'page mismatch'; END IF;
 IF (result->'items'->0) ? 'authorId' OR result->'items'->0->>'body'='internal note' THEN RAISE EXCEPTION 'comment disclosure'; END IF;
 result:=public.list_own_application_comments(u,a,(result->>'nextBefore')::uuid,1);
 IF jsonb_array_length(result->'items')<>1 OR result->>'nextBefore' IS NOT NULL OR result->'items'->0->>'body'='internal note' THEN RAISE EXCEPTION 'continuation mismatch'; END IF;
 BEGIN PERFORM public.list_own_application_comments(other_u,a,NULL,10); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross-party read'; END IF;
 denied:=false;UPDATE public.users SET status='suspended' WHERE id=u;
 BEGIN PERFORM public.list_own_application_comments(u,a,NULL,10); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive actor read'; END IF;
END $$;
ROLLBACK;
