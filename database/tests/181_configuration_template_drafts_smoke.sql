-- Disposable-only smoke test for migration 181 after all migrations and seeds.
BEGIN;
DO $$
DECLARE owner_id uuid; outsider uuid; rid uuid; pid uuid; stage_id uuid; wf_code text:='cfg_wf_'||replace(uuidv7()::text,'-','');
 step_code text:='cfg_step_'||replace(uuidv7()::text,'-',''); key_id uuid:=uuidv7(); items jsonb; step_items jsonb; wf jsonb; newer jsonb; st jsonb;
 opts jsonb; denied boolean; initial_audit bigint; initial_requests bigint; initial_shipments bigint;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('cfg-tpl-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('cfg-outsider-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO outsider;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 SELECT id INTO STRICT rid FROM public.roles WHERE code='reviewer';
 SELECT id INTO STRICT pid FROM public.permissions WHERE code='application.approve';
 SELECT id INTO STRICT stage_id FROM public.shipment_stages WHERE stage_no=1;
 opts:=public.configuration_candidate_template_options(owner_id);
 IF opts->'publicationAuthority' IS DISTINCT FROM 'false'::jsonb OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(opts->'rolePermissions') x WHERE x->>'roleId'=rid::text AND x->>'permissionId'=pid::text) OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(opts->'stages') x WHERE x->>'id'=stage_id::text) THEN RAISE EXCEPTION 'editor options invalid'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_options(outsider); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized options accepted'; END IF;
 IF NOT has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_template_options(uuid)','EXECUTE') THEN RAISE EXCEPTION 'options grant missing'; END IF;
 SELECT count(*) INTO initial_audit FROM public.audit_logs WHERE action='configuration.template.draft';
 SELECT count(*) INTO initial_requests FROM public.approval_requests;
 SELECT count(*) INTO initial_shipments FROM public.shipment_steps;
 items:=jsonb_build_array(jsonb_build_object('sequence',1,'name','Independent review','roleId',rid,'permissionId',pid,'requiredApprovals',1,'makerChecker',true,'allowOwnerOverride',false));
 step_items:=jsonb_build_array(jsonb_build_object('sequence',1,'name','Purchase','plannedDurationDays',2,'stageId',stage_id,'verificationRequired',true));
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(outsider,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized draft accepted'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(owner_id,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,jsonb_set(items,'{0,makerChecker}','false'),'test'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'maker-checker weakening accepted'; END IF;
 IF public.configuration_candidate_template_outcome(owner_id,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test') IS DISTINCT FROM '{"state":"not_observed","receipt":null,"publicationAuthority":false}'::jsonb THEN RAISE EXCEPTION 'missing template outcome should not be observed'; END IF;
 wf:=public.configuration_candidate_template_save(owner_id,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test');
 IF public.configuration_candidate_template_outcome(owner_id,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test') IS DISTINCT FROM jsonb_build_object('state','recorded','receipt',wf,'publicationAuthority',false) THEN RAISE EXCEPTION 'recorded template outcome mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_outcome(owner_id,key_id,'workflow',wf_code,'Different','identity_kyc',NULL,items,'test'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'conflicting template outcome accepted'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_outcome(outsider,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized template outcome accepted'; END IF;
 IF wf->>'status'<>'draft' OR wf->'revision'<>'1'::jsonb OR wf->'publicationAuthority'<>'false'::jsonb OR wf->'items' IS DISTINCT FROM items THEN RAISE EXCEPTION 'incorrect workflow draft'; END IF;
 IF wf IS DISTINCT FROM public.configuration_candidate_template_save(owner_id,key_id,'workflow',wf_code,'Draft','identity_kyc',NULL,items,'test') THEN RAISE EXCEPTION 'draft replay mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(owner_id,key_id,'workflow',wf_code,'Different','identity_kyc',NULL,items,'test'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'conflicting replay accepted'; END IF;
 -- Publish only a synthetic fixture through existing guards, not a candidate command.
 UPDATE public.approval_workflows SET status='published',published_at=now() WHERE id=(wf->>'id')::uuid;
 wf:=public.configuration_candidate_template_read(owner_id,'workflow',(wf->>'id')::uuid);
 newer:=public.configuration_candidate_template_save(owner_id,uuidv7(),'workflow',wf_code,'Revision two','identity_kyc',wf,items,'edit');
 IF newer->'revision'<>'2'::jsonb OR newer->>'status'<>'draft' OR wf IS DISTINCT FROM public.configuration_candidate_template_read(owner_id,'workflow',(wf->>'id')::uuid) THEN RAISE EXCEPTION 'published history changed'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(owner_id,uuidv7(),'workflow',wf_code,'Stale edit','identity_kyc',wf,items,'edit'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale template accepted'; END IF;
 st:=public.configuration_candidate_template_save(owner_id,uuidv7(),'step',step_code,'Shipment draft',NULL,NULL,step_items,'test');
 IF st->'items' IS DISTINCT FROM step_items OR st->>'status'<>'draft' THEN RAISE EXCEPTION 'incorrect step draft'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(owner_id,uuidv7(),'step',step_code,'Invalid',NULL,st,jsonb_set(step_items,'{0,plannedDurationDays}','1.5'),'edit'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'fractional Step duration accepted'; END IF;
 denied:=false;
 BEGIN PERFORM public.configuration_candidate_template_save(owner_id,uuidv7(),'step',step_code,'Invalid',NULL,st,jsonb_set(step_items,'{0,sequence}','2'),'edit'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unordered Step accepted'; END IF;
 newer:=public.configuration_candidate_template_save(owner_id,uuidv7(),'step',step_code,'Shipment revision two',NULL,st,jsonb_set(step_items,'{0,plannedDurationDays}','3'),'edit');
 IF newer->'revision'<>'2'::jsonb OR st IS DISTINCT FROM public.configuration_candidate_template_read(owner_id,'step',(st->>'id')::uuid) THEN RAISE EXCEPTION 'original Step draft changed'; END IF;
 IF (SELECT count(*) FROM public.approval_requests)<>initial_requests OR (SELECT count(*) FROM public.shipment_steps)<>initial_shipments THEN RAISE EXCEPTION 'existing execution records changed'; END IF;
 IF (SELECT count(*) FROM public.audit_logs WHERE action='configuration.template.draft')<>initial_audit+4 THEN RAISE EXCEPTION 'draft audit mismatch'; END IF;
 IF NOT has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_template_save(uuid,uuid,text,text,text,text,jsonb,jsonb,text)','EXECUTE')
 OR NOT has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_template_read(uuid,text,uuid)','EXECUTE')
 OR NOT has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_template_outcome(uuid,uuid,text,text,text,text,jsonb,jsonb,text)','EXECUTE')
 OR has_function_privilege('shehnat_api_staff_review','public.configuration_candidate_template_snapshot(text,uuid)','EXECUTE')
 OR has_table_privilege('shehnat_api_staff_review','public.configuration_template_draft_receipts','INSERT') THEN RAISE EXCEPTION 'incorrect restricted draft privileges'; END IF;
END $$;
ROLLBACK;
