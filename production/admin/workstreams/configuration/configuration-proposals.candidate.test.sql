-- Disposable-only test; run after configuration-proposals.candidate.sql.
-- Requires clean baseline seeds; all fixtures and commands are rolled back.
BEGIN;
DO $$
DECLARE maker uuid; checker uuid; outsider uuid; rule_id uuid; rule_before jsonb;
 proposal_key uuid:=uuidv7(); review_key uuid:=uuidv7(); p jsonb; d jsonb;
 corrected jsonb; corrected_id uuid; p_id uuid; rejected boolean; audit_before bigint;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('cfg-maker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO maker;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('cfg-checker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO checker;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('cfg-outsider-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO outsider;
 INSERT INTO public.user_roles(user_id,role_id) SELECT maker,id FROM public.roles WHERE code='owner';
 INSERT INTO public.user_roles(user_id,role_id) SELECT checker,id FROM public.roles WHERE code='owner';
 IF EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE code='listing_settlement' AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN
  RAISE EXCEPTION 'test requires clean financial rule seed';
 END IF;
 INSERT INTO public.financial_rule_versions(code,revision,name,parameters,calculation_version,status,created_by,approved_by,approved_at,effective_from)
 VALUES('listing_settlement',1000001,'Synthetic only','{"shareholderShareBps":7500,"waiverStandInBps":2000,"unrelated":{"kept":true}}','ci-only','approved',maker,checker,now(),now()-interval '1 day') RETURNING id INTO rule_id;
 SELECT to_jsonb(r) INTO rule_before FROM public.financial_rule_versions r WHERE id=rule_id;
 SELECT count(*) INTO audit_before FROM public.audit_logs WHERE action IN ('configuration.proposal.record','configuration.proposal.review');
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_propose(outsider,proposal_key,rule_id,1000001,'{"shareholderShareBps":7501}','test'); EXCEPTION WHEN insufficient_privilege THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'unauthorized proposal accepted'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_propose(maker,proposal_key,rule_id,1000001,'{"waiverStandInBps":2001.5}','test'); EXCEPTION WHEN invalid_parameter_value THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'fractional proposal accepted'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_propose(maker,proposal_key,rule_id,1000001,'{"depositTimeoutDays":15}','test'); EXCEPTION WHEN invalid_parameter_value THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'unpinned timeout proposal accepted'; END IF;
 p:=public.configuration_candidate_propose(maker,proposal_key,rule_id,1000001,'{"shareholderShareBps":7501,"waiverStandInBps":2001}','test');
 p_id:=(p->>'id')::uuid;
 IF p->'after' IS DISTINCT FROM '{"shareholderShareBps":7501,"waiverStandInBps":2001,"reserveShareBps":2499}'::jsonb OR p->'executionAuthority' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'incorrect proposal receipt'; END IF;
 IF (SELECT proposed_parameters->'unrelated' FROM public.configuration_rule_proposals WHERE id=p_id) IS DISTINCT FROM '{"kept":true}'::jsonb THEN RAISE EXCEPTION 'unrelated rule settings lost'; END IF;
 IF p IS DISTINCT FROM public.configuration_candidate_propose(maker,proposal_key,rule_id,1000001,'{"waiverStandInBps":2001,"shareholderShareBps":7501}','test') THEN RAISE EXCEPTION 'proposal replay mismatch'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_propose(maker,proposal_key,rule_id,1000001,'{"shareholderShareBps":7502}','test'); EXCEPTION WHEN unique_violation THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'conflicting proposal replay accepted'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_review(maker,review_key,p_id,1,'approve','test'); EXCEPTION WHEN insufficient_privilege THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'self review accepted'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_review(outsider,review_key,p_id,1,'approve','test'); EXCEPTION WHEN insufficient_privilege THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'unauthorized review accepted'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_review(checker,review_key,p_id,2,'approve','test'); EXCEPTION WHEN serialization_failure THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'stale review accepted'; END IF;
 d:=public.configuration_candidate_review(checker,review_key,p_id,1,'return','correct');
 IF d->'executionAuthority' IS DISTINCT FROM 'false'::jsonb OR d->'published' IS DISTINCT FROM 'false'::jsonb THEN RAISE EXCEPTION 'review grants authority'; END IF;
 IF d IS DISTINCT FROM public.configuration_candidate_review(checker,review_key,p_id,1,'return','correct') THEN RAISE EXCEPTION 'review replay mismatch'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_review(checker,review_key,p_id,1,'approve','correct'); EXCEPTION WHEN unique_violation THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'conflicting review replay accepted'; END IF;
 corrected:=public.configuration_candidate_propose(maker,uuidv7(),rule_id,1000001,'{"shareholderShareBps":7502}','correction',p_id);
 corrected_id:=(corrected->>'id')::uuid;
 IF corrected->'revision' IS DISTINCT FROM '2'::jsonb OR corrected->>'supersedesId' IS DISTINCT FROM p_id::text THEN RAISE EXCEPTION 'correction not versioned'; END IF;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_propose(maker,uuidv7(),rule_id,1000001,'{"shareholderShareBps":7503}','duplicate correction',p_id); EXCEPTION WHEN serialization_failure THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'second correction accepted'; END IF;
 PERFORM public.configuration_candidate_review(checker,uuidv7(),corrected_id,2,'approve','examined');
 rejected:=false;
 BEGIN UPDATE public.configuration_rule_proposals SET reason='altered' WHERE id=p_id; EXCEPTION WHEN object_not_in_prerequisite_state THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'proposal mutation accepted'; END IF;
 rejected:=false;
 BEGIN DELETE FROM public.configuration_rule_reviews WHERE proposal_id=p_id; EXCEPTION WHEN object_not_in_prerequisite_state THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'review deletion accepted'; END IF;
 IF rule_before IS DISTINCT FROM (SELECT to_jsonb(r) FROM public.financial_rule_versions r WHERE id=rule_id) THEN RAISE EXCEPTION 'existing rule modified'; END IF;
 IF (SELECT count(*) FROM public.audit_logs WHERE action IN ('configuration.proposal.record','configuration.proposal.review'))<>audit_before+4 THEN RAISE EXCEPTION 'audit evidence count mismatch'; END IF;
 IF has_table_privilege('shehnat_api_staff_review','public.configuration_rule_proposals','INSERT')
 OR has_table_privilege('shehnat_api_staff_review','public.configuration_rule_reviews','SELECT')
 OR has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_propose(uuid,uuid,uuid,integer,jsonb,text,uuid)','EXECUTE')
 OR has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_review(uuid,uuid,uuid,integer,text,text)','EXECUTE') THEN RAISE EXCEPTION 'runtime capability expanded'; END IF;
 -- Force a stale baseline before independent review; still no live or historical data.
 p:=public.configuration_candidate_propose(maker,uuidv7(),rule_id,1000001,'{"shareholderShareBps":7504}','stale fixture');
 UPDATE public.financial_rule_versions SET status='retired',effective_to=now() WHERE id=rule_id;
 rejected:=false;
 BEGIN PERFORM public.configuration_candidate_review(checker,uuidv7(),(p->>'id')::uuid,1,'approve','stale'); EXCEPTION WHEN serialization_failure THEN rejected:=true; END;
 IF NOT rejected THEN RAISE EXCEPTION 'review with retired rule accepted'; END IF;
END $$;
ROLLBACK;
