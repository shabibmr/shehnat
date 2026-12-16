BEGIN;
DO $$
DECLARE own uuid; u uuid; other_id uuid; d uuid; h text; r jsonb; denied boolean:=false; body_text text:='Synthetic history fixture.';
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','staff','active') RETURNING id INTO own;
 INSERT INTO public.user_roles(user_id,role_id) SELECT own,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','customer','active') RETURNING id INTO u;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','customer','active') RETURNING id INTO other_id;
 h:=encode(sha256(convert_to(body_text,'UTF8')),'hex');
 INSERT INTO public.legal_documents(code,locale,revision,title,body,content_hash,created_by) VALUES('synthetic-consent-history','en',1,'Synthetic',body_text,h,own) RETURNING id INTO d;
 UPDATE public.legal_documents SET status='published',published_by=own,effective_from=now()-interval '1 day' WHERE id=d;
 PERFORM public.accept_effective_legal_document(u,d,h,'history-key','history-request');
 UPDATE public.legal_documents SET status='retired',retired_at=now() WHERE id=d;
 r:=public.list_own_legal_consents(u,NULL,1);
 IF jsonb_array_length(r->'items')<>1 OR r->'items'->0->>'legalDocumentId' IS DISTINCT FROM d::text OR r->>'nextBefore' IS NOT NULL OR (r->'items'->0) ? 'body' THEN RAISE EXCEPTION 'historical receipt mismatch'; END IF;
 IF jsonb_array_length(public.list_own_legal_consents(other_id,NULL,1)->'items')<>0 THEN RAISE EXCEPTION 'cross-user receipt leak'; END IF;
 UPDATE public.users SET status='suspended' WHERE id=u;
 BEGIN PERFORM public.list_own_legal_consents(u,NULL,1); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive user read receipt'; END IF;
END $$;
ROLLBACK;
