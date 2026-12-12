BEGIN;
DO $$ BEGIN
 IF has_function_privilege('shehnat_api_trade','public.list_reconciliation_diagnostics(uuid,uuid,integer)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.read_reconciliation_diagnostic(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'diagnostic history exposed'; END IF;
END $$;
-- Positive operator import/replay, exact bytes, exclusive page traversal, and denial.
DO $$
DECLARE actor uuid; outsider uuid; finance_role uuid; first_id uuid; second_id uuid; ordered_ids uuid[];
 report_a text:='{ "releaseCertified": false, "note": "first" }'; report_b text:='{ "releaseCertified": false, "note": "second" }';
 hash_a text; hash_b text; page jsonb; retrieved jsonb; denied boolean;
BEGIN
 SELECT id INTO STRICT finance_role FROM public.roles WHERE code='finance' AND is_active;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO actor;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO outsider;
 INSERT INTO public.user_roles(user_id,role_id) VALUES(actor,finance_role);
 hash_a:=encode(sha256(convert_to(report_a,'UTF8')),'hex');hash_b:=encode(sha256(convert_to(report_b,'UTF8')),'hex');
 first_id:=public.import_reconciliation_diagnostic(actor,report_a,hash_a);
 second_id:=public.import_reconciliation_diagnostic(actor,report_b,hash_b);
 IF public.import_reconciliation_diagnostic(actor,report_a,hash_a) IS DISTINCT FROM first_id OR first_id=second_id THEN RAISE EXCEPTION 'import replay identity mismatch'; END IF;
 SELECT array_agg(x ORDER BY x DESC) INTO ordered_ids FROM unnest(ARRAY[first_id,second_id]) x;
 retrieved:=public.read_reconciliation_diagnostic(actor,first_id);
 IF retrieved->>'reportText' IS DISTINCT FROM report_a OR retrieved->>'sha256' IS DISTINCT FROM hash_a OR retrieved->'releaseCertified' IS DISTINCT FROM 'false'::jsonb OR retrieved->'provenanceVerified' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'exact report retrieval failed'; END IF;
 page:=public.list_reconciliation_diagnostics(actor,NULL,1);
 IF jsonb_array_length(page->'items')<>1 OR (page->'items'->0->>'id')::uuid IS DISTINCT FROM ordered_ids[1] OR (page->>'nextBefore')::uuid IS DISTINCT FROM ordered_ids[1] OR page->'provenanceVerified' IS DISTINCT FROM 'false'::jsonb OR (page->'items'->0) ? 'reportText' THEN RAISE EXCEPTION 'first metadata page mismatch'; END IF;
 page:=public.list_reconciliation_diagnostics(actor,ordered_ids[1],1);
 IF jsonb_array_length(page->'items')<>1 OR (page->'items'->0->>'id')::uuid IS DISTINCT FROM ordered_ids[2] OR page->'nextBefore' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'exclusive terminal page mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM public.read_reconciliation_diagnostic(outsider,first_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized report retrieval'; END IF;
 denied:=false;
 BEGIN PERFORM public.list_reconciliation_diagnostics(outsider,NULL,1); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized metadata listing'; END IF;
END $$;
ROLLBACK;
