BEGIN;
DO $$
DECLARE denied boolean:=false; owner_id uuid; outsider uuid; k text; result jsonb; rule_id uuid; workflow_id uuid; step_id uuid; template_id uuid; item_id uuid; role_id uuid; permission_id uuid; cmd text; before_state jsonb;
BEGIN
 IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid='public.owner_configuration_catalogue(uuid,text,integer)'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'PUBLIC catalogue privilege'; END IF;
 IF NOT has_function_privilege('shehnat_api_staff_review','public.owner_configuration_catalogue(uuid,text,integer)','EXECUTE') THEN RAISE EXCEPTION 'restricted catalogue grant missing'; END IF;
 BEGIN PERFORM public.owner_configuration_catalogue(NULL,'financial-rules',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing owner accepted'; END IF;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('catalogue-owner@example.invalid','synthetic','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('catalogue-outsider@example.invalid','synthetic','staff','active') RETURNING id INTO outsider;
 denied:=false;
 BEGIN PERFORM public.owner_configuration_catalogue(outsider,'financial-rules',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner catalogue accepted'; END IF;
 FOREACH k IN ARRAY ARRAY['financial-rules','approval-workflows','step-templates'] LOOP
  result:=public.owner_configuration_catalogue(owner_id,k,0);
  IF jsonb_typeof(result->'items') IS DISTINCT FROM 'array' OR jsonb_typeof(result->'hasMore') IS DISTINCT FROM 'boolean' OR jsonb_array_length(result->'items')>100 THEN RAISE EXCEPTION 'invalid catalogue shape'; END IF;
 END LOOP;
 denied:=false;
 BEGIN PERFORM public.owner_configuration_catalogue(owner_id,'financial-rules',100001); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid catalogue offset accepted'; END IF;
 -- Future-dated, rollback-only fixtures demonstrate existing immutable guards.
 -- They never approve a real financial rule or publish a real workflow.
 INSERT INTO public.financial_rule_versions(code,revision,name,parameters,calculation_version,status,created_by)
 VALUES('ci_config_'||left(uuidv7()::text,30),1,'Synthetic future rule','{}','ci','draft',outsider) RETURNING id INTO rule_id;
 UPDATE public.financial_rule_versions SET status='approved',approved_by=owner_id,approved_at=now(),effective_from='2099-01-01T00:00:00Z' WHERE id=rule_id;
 INSERT INTO public.approval_workflows(code,revision,name,subject_type,created_by)
 VALUES('ci_config_'||uuidv7(),'1','Synthetic workflow','identity_kyc',owner_id) RETURNING id INTO workflow_id;
 SELECT id INTO STRICT role_id FROM public.roles WHERE code='reviewer';
 SELECT id INTO STRICT permission_id FROM public.permissions WHERE code='application.review';
 INSERT INTO public.approval_workflow_steps(workflow_id,sequence_no,name,required_role_id,required_permission_id,maker_checker)
 VALUES(workflow_id,1,'Synthetic review',role_id,permission_id,true) RETURNING id INTO step_id;
 UPDATE public.approval_workflows SET status='published',published_at=now() WHERE id=workflow_id;
 INSERT INTO public.step_templates(code,revision,name) VALUES('ci_config_'||uuidv7(),1,'Synthetic template') RETURNING id INTO template_id;
 INSERT INTO public.step_template_items(template_id,sequence_no,name,planned_duration_days) VALUES(template_id,1,'Synthetic step',1) RETURNING id INTO item_id;
 UPDATE public.step_templates SET status='published' WHERE id=template_id;
 before_state:=jsonb_build_object('rule',(SELECT to_jsonb(r) FROM financial_rule_versions r WHERE id=rule_id),'workflow',(SELECT to_jsonb(w) FROM approval_workflows w WHERE id=workflow_id),'step',(SELECT to_jsonb(s) FROM approval_workflow_steps s WHERE id=step_id),'template',(SELECT to_jsonb(t) FROM step_templates t WHERE id=template_id),'item',(SELECT to_jsonb(i) FROM step_template_items i WHERE id=item_id));
 FOREACH cmd IN ARRAY ARRAY[
  format('UPDATE public.financial_rule_versions SET parameters=''{"changed":true}'' WHERE id=%L',rule_id),
  format('UPDATE public.financial_rule_versions SET effective_from=''2100-01-01T00:00:00Z'' WHERE id=%L',rule_id),
  format('DELETE FROM public.financial_rule_versions WHERE id=%L',rule_id),
  format('UPDATE public.approval_workflows SET name=''Changed'' WHERE id=%L',workflow_id),
  format('UPDATE public.approval_workflow_steps SET maker_checker=false WHERE id=%L',step_id),
  format('DELETE FROM public.approval_workflow_steps WHERE id=%L',step_id),
  format('UPDATE public.step_templates SET name=''Changed'' WHERE id=%L',template_id),
  format('UPDATE public.step_template_items SET planned_duration_days=2 WHERE id=%L',item_id),
  format('DELETE FROM public.step_template_items WHERE id=%L',item_id)
 ] LOOP
  denied:=false;
  BEGIN EXECUTE cmd;
  EXCEPTION WHEN raise_exception THEN
   IF SQLERRM NOT IN ('approved financial rule is immutable','published workflow is immutable','workflow steps are immutable after publication','published template immutable') THEN RAISE; END IF;
   denied:=true;
  END;
  IF NOT denied THEN RAISE EXCEPTION 'historical configuration mutation accepted: %',cmd; END IF;
 END LOOP;
 IF before_state IS DISTINCT FROM jsonb_build_object('rule',(SELECT to_jsonb(r) FROM financial_rule_versions r WHERE id=rule_id),'workflow',(SELECT to_jsonb(w) FROM approval_workflows w WHERE id=workflow_id),'step',(SELECT to_jsonb(s) FROM approval_workflow_steps s WHERE id=step_id),'template',(SELECT to_jsonb(t) FROM step_templates t WHERE id=template_id),'item',(SELECT to_jsonb(i) FROM step_template_items i WHERE id=item_id)) THEN RAISE EXCEPTION 'historical configuration changed'; END IF;
END $$;
ROLLBACK;
