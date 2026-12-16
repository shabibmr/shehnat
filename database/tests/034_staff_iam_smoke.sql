BEGIN;
DO $$
DECLARE owner_id uuid; reviewer_id uuid; uid uuid; denied boolean; ver integer;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 reviewer_id:=public.iam_provision_staff(owner_id,'https://securetoken.google.com/test',uuidv7()::text,uuidv7()::text||'@example.invalid','reviewer','CI test');
 IF NOT EXISTS(SELECT 1 FROM public.audit_logs WHERE actor_id=owner_id AND entity_id=reviewer_id AND action='staff.provision') THEN RAISE EXCEPTION 'missing audit'; END IF;
 denied:=false;
 BEGIN PERFORM public.iam_provision_staff(reviewer_id,'https://securetoken.google.com/test',uuidv7()::text,uuidv7()::text||'@example.invalid','owner','invalid'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer escalated'; END IF;
 ver:=public.iam_set_staff_status(owner_id,reviewer_id,1,'suspended','CI suspension');
 IF ver<>2 OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=reviewer_id AND status='suspended') THEN RAISE EXCEPTION 'suspension failed'; END IF;
 denied:=false;
 BEGIN PERFORM public.iam_set_staff_status(owner_id,reviewer_id,1,'active','stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale status accepted'; END IF;
 PERFORM public.iam_set_staff_status(owner_id,reviewer_id,2,'active','CI activation');
 IF has_function_privilege('shehnat_api_staff_review','public.iam_provision_staff(uuid,text,text,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_staff_review','public.iam_set_staff_status(uuid,uuid,integer,text,text)','EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review','public.staff_eligible_reviewers(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect IAM grants'; END IF;
 denied:=false;
 BEGIN PERFORM public.staff_eligible_reviewers(reviewer_id,uuidv7()); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown request exposed'; END IF;
END $$;
ROLLBACK;
