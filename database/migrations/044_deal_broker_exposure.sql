BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Zero is an explicitly unconfigured sentinel; never invent a live credit limit.
INSERT INTO public.system_settings(key,value,value_type,category,description,is_editable)
VALUES('manager.default_exposure_limit','0'::jsonb,'number','manager','Default exposure in USD cents; zero means unconfigured',true)
ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.manager_exposure_default()
RETURNS TABLE(limit_cents bigint,setting_version integer) LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.system_settings%ROWTYPE;
BEGIN
 SELECT * INTO s FROM public.system_settings WHERE key='manager.default_exposure_limit' FOR SHARE;
 IF NOT FOUND THEN RETURN QUERY SELECT NULL::bigint,NULL::integer; RETURN; END IF;
 IF s.value_type<>'number' OR s.value::text !~ '^[0-9]{1,18}$' THEN RAISE EXCEPTION 'invalid_default_exposure' USING ERRCODE='23514'; END IF;
 RETURN QUERY SELECT nullif(s.value::text::bigint,0),s.version;
END $$;
REVOKE ALL ON FUNCTION public.manager_exposure_default() FROM PUBLIC;
CREATE FUNCTION public.staff_manager_exposure(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d record;
BEGIN
 -- Reuse the same request-scoped authorization as the existing detail endpoint.
 PERFORM public.staff_application_review(p_actor,p_request,'manager_registration','detail');
 SELECT * INTO d FROM public.manager_exposure_default();
 RETURN jsonb_build_object('defaultExposureLimitCents',d.limit_cents::text,'exposureSettingVersion',d.setting_version,'canOverrideExposureLimit',public.common_is_owner(p_actor));
END $$;
REVOKE ALL ON FUNCTION public.staff_manager_exposure(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_manager_exposure(uuid,uuid) TO shehnat_api_staff_review;
CREATE FUNCTION public.owner_set_manager_exposure(p_actor uuid,p_version integer,p_limit bigint,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.system_settings%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_limit IS NULL OR p_limit<=0 OR p_limit>999999999999999999 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid exposure setting' USING ERRCODE='22023'; END IF;
 SELECT * INTO s FROM public.system_settings WHERE key='manager.default_exposure_limit' FOR UPDATE;
 IF NOT FOUND OR s.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 UPDATE public.system_settings SET value=to_jsonb(p_limit),version=version+1,updated_at=now() WHERE id=s.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.default_exposure.update','system_setting',s.id,jsonb_build_object('previousCents',s.value::text,'newCents',p_limit::text,'previousVersion',s.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('defaultExposureLimitCents',p_limit::text,'version',s.version+1);
END $$;
REVOKE ALL ON FUNCTION public.owner_set_manager_exposure(uuid,integer,bigint,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_set_manager_exposure(uuid,integer,bigint,text) TO shehnat_api_staff_review;
CREATE OR REPLACE FUNCTION manager_decide_registration(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_profile jsonb,p_limit bigint,p_verified boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; country_v uuid; document_v uuid; role_v uuid; default_limit bigint; setting_version integer; limit_source text;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid manager decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='manager_registration' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale manager review' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
 IF p_verified IS DISTINCT FROM true THEN RAISE EXCEPTION 'trading_verification_required' USING ERRCODE='23514'; END IF;
 SELECT d.limit_cents,d.setting_version INTO default_limit,setting_version FROM public.manager_exposure_default() d;
 IF p_limit IS NOT NULL AND (p_limit<=0 OR p_limit>999999999999999999) THEN RAISE EXCEPTION 'invalid_exposure_limit' USING ERRCODE='23514'; END IF;
 IF p_limit IS NOT NULL AND p_limit IS DISTINCT FROM default_limit AND NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_exposure_override_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL THEN p_limit:=default_limit; END IF;
 IF p_limit IS NULL THEN RAISE EXCEPTION 'default_exposure_unconfigured' USING ERRCODE='23514'; END IF;
 limit_source:=CASE WHEN p_limit IS DISTINCT FROM default_limit THEN 'owner_override' ELSE 'default' END;
 IF limit_source='owner_override' AND length(btrim(coalesce(p_reason,'')))=0 THEN RAISE EXCEPTION 'exposure_override_reason_required' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_profile) IS DISTINCT FROM 'object' OR coalesce(length(btrim(p_profile->>'tradingName')),0) NOT BETWEEN 1 AND 200 OR coalesce(length(btrim(p_profile->>'activities')),0) NOT BETWEEN 1 AND 1500 OR length(p_profile->>'registrationNumber')>100 OR coalesce(p_profile->>'yearsOfExperience','') !~ '^[0-9]{1,3}$' OR coalesce(p_profile->>'previousShipmentCount','') !~ '^[0-9]{1,6}$' OR p_profile->'acknowledged' IS DISTINCT FROM 'true'::jsonb OR p_profile->>'registrationCountryId' IS NULL OR p_profile->>'documentVersionId' IS NULL THEN RAISE EXCEPTION 'invalid_manager_profile' USING ERRCODE='23514'; END IF;
 IF (p_profile->>'yearsOfExperience')::integer>100 OR (p_profile->>'previousShipmentCount')::integer>100000 THEN RAISE EXCEPTION 'invalid_manager_profile' USING ERRCODE='23514'; END IF;
 country_v:=(p_profile->>'registrationCountryId')::uuid; document_v:=(p_profile->>'documentVersionId')::uuid;
 IF NOT EXISTS(SELECT 1 FROM public.parties pt JOIN public.users u ON u.id=pt.user_id JOIN public.countries co ON co.id=country_v WHERE pt.id=p.id AND pt.status='active' AND pt.kyc_status='approved' AND u.status='active' AND co.is_active AND NOT EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (co.id,pt.residence_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=pt.id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pt.id AND role_code='manager' AND status IN ('active','suspended','revoked'))) THEN RAISE EXCEPTION 'manager_not_eligible' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_links dl JOIN public.document_versions dv ON dv.id=dl.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE dl.application_version_id=v.id AND d.owner_party_id=p.id AND dv.id=document_v AND d.status='active' AND dv.scan_status='clean' AND d.document_type='trading_profile') THEN RAISE EXCEPTION 'trading_evidence_required' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 IF r.status='pending' THEN RETURN jsonb_build_object('status',r.status,'version',r.version); END IF;
 IF r.status='approved' THEN
 INSERT INTO public.manager_profiles(party_id,trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at) VALUES(p.id,p_profile->>'tradingName',country_v,p_profile->>'registrationNumber',p_profile->>'activities',(p_profile->>'yearsOfExperience')::integer,(p_profile->>'previousShipmentCount')::integer,p_limit,now());
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p.id,'manager','active',p_actor,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id INTO role_v;
 IF role_v IS NULL THEN RAISE EXCEPTION 'manager_role_requires_review'; END IF;
 UPDATE public.applications SET status='approved',approved_at=now(),version=version+1,updated_at=now() WHERE id=a.id;
 ELSE
 UPDATE public.applications SET status=r.status,rejected_at=CASE WHEN r.status='rejected' THEN now() ELSE NULL END,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.'||r.status,'application',a.id,CASE WHEN r.status='approved' THEN jsonb_build_object('tradingVerified',true,'exposureLimitCents',p_limit::text,'exposureSource',limit_source,'defaultExposureLimitCents',default_limit::text,'settingVersion',setting_version,'overrideReason',CASE WHEN limit_source='owner_override' THEN btrim(p_reason) ELSE NULL END) ELSE jsonb_build_object('from',a.status,'to',r.status,'revision',v.revision,'reason',p_reason,'approvalRequestId',r.id) END);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','manager.'||r.status,'manager:'||v.id||':notification','delivered',now());
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.'||r.status,'application',a.id,'manager:'||v.id||':'||r.status);
 RETURN jsonb_build_object('status',r.status,'version',r.version,'managerActivated',r.status='approved','exposureLimitCents',CASE WHEN r.status='approved' THEN p_limit::text ELSE NULL END);
END $$;
COMMIT;
