BEGIN;
DO $$
DECLARE own uuid; u uuid; d uuid; h text; r jsonb; second jsonb; denied boolean; body_text text:='Synthetic test content; never publish outside this rollback fixture.';
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','staff','active') RETURNING id INTO own;
 INSERT INTO public.user_roles(user_id,role_id) SELECT own,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!synthetic','customer','active') RETURNING id INTO u;
 h:=encode(sha256(convert_to(body_text,'UTF8')),'hex');
 INSERT INTO public.legal_documents(code,locale,revision,title,body,content_hash,created_by) VALUES('synthetic-consent-test','en',1,'Synthetic',body_text,h,own) RETURNING id INTO d;
 UPDATE public.legal_documents SET status='published',published_by=own,effective_from=now()-interval '1 day' WHERE id=d;
 IF public.read_effective_legal_document('synthetic-consent-test','en')->>'id' IS DISTINCT FROM d::text THEN RAISE EXCEPTION 'effective document mismatch'; END IF;
 r:=public.accept_effective_legal_document(u,d,h,'test-key','test-request');
 second:=public.accept_effective_legal_document(u,d,h,'test-key','second-request');
 IF r IS DISTINCT FROM second OR (SELECT count(*) FROM public.user_consents WHERE user_id=u AND legal_document_id=d)<>1 OR (SELECT count(*) FROM public.audit_logs WHERE actor_id=u AND action='legal.accept')<>1 THEN RAISE EXCEPTION 'consent replay mismatch'; END IF;
 denied:=false;BEGIN PERFORM public.accept_effective_legal_document(u,d,repeat('a',64),'test-key','conflict');EXCEPTION WHEN serialization_failure THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'changed key content accepted'; END IF;
 UPDATE public.legal_documents SET status='retired',retired_at=now() WHERE id=d;
 denied:=false;BEGIN PERFORM public.accept_effective_legal_document(u,d,h,'new-key','retired');EXCEPTION WHEN serialization_failure THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'retired consent accepted'; END IF;
 IF has_table_privilege('shehnat_api_onboarding','public.user_consents','INSERT,UPDATE,DELETE') THEN RAISE EXCEPTION 'raw consent mutation exposed'; END IF;
END $$;
ROLLBACK;
