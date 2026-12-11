BEGIN;
-- Read-only first slice; no lifecycle or financial mutations.
CREATE FUNCTION public.owner_deal_broker_directory(p_actor uuid,p_after uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.party_id),'[]'::jsonb) INTO result FROM (
   SELECT m.party_id,m.trading_name,m.exposure_limit::text AS exposure_limit_cents,
     m.version AS profile_version,r.status AS role_status,r.version AS role_version
   FROM public.manager_profiles m
   JOIN public.party_roles r ON r.party_id=m.party_id AND r.role_code='manager'
   WHERE (p_after IS NULL OR m.party_id>p_after)
   ORDER BY m.party_id LIMIT (p_limit+1)
 ) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,
   'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'party_id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_directory(uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_directory(uuid,uuid,integer) TO shehnat_api_staff_review;

-- Amend exposure only; existing listings, contributions and journals are never changed.
-- Same party-first lock as trade submission and final approval's NOWAIT check.
CREATE FUNCTION public.owner_deal_broker_exposure_change(p_actor uuid,p_party uuid,p_profile_version integer,p_role_version integer,p_limit bigint,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE m public.manager_profiles%ROWTYPE; r public.party_roles%ROWTYPE; old_limit bigint;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 999999999999999999 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 OR p_profile_version IS NULL OR p_role_version IS NULL THEN RAISE EXCEPTION 'invalid exposure change' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO m FROM public.manager_profiles WHERE party_id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='manager' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF m.version<>p_profile_version OR r.version<>p_role_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF r.status NOT IN ('active','suspended') OR m.approved_at IS NULL OR m.exposure_limit IS NOT DISTINCT FROM p_limit THEN RAISE EXCEPTION 'invalid exposure change' USING ERRCODE='22023'; END IF;
 old_limit:=m.exposure_limit;
 UPDATE public.manager_profiles SET exposure_limit=p_limit,version=version+1,updated_at=now() WHERE id=m.id RETURNING * INTO m;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','manager.exposure.update','manager_profile',m.id,jsonb_build_object('partyId',p_party,'previousCents',old_limit::text,'newCents',p_limit::text,'profileVersion',m.version,'roleVersion',r.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('partyId',p_party,'exposureLimitCents',p_limit::text,'profileVersion',m.version,'roleVersion',r.version);
END $$;
-- Initial approval history comes only from actual scoped manager.approved audit records.
-- Historical unknown source, version and reason stay null; never infer the initial limit from current profile.
CREATE FUNCTION public.owner_deal_broker_exposure_history(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean; profile_id uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT id INTO profile_id FROM public.manager_profiles WHERE party_id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
 SELECT h.* FROM (
 SELECT a.id,a.actor_id,a.created_at,'amendment'::text AS kind,a.details->>'previousCents' AS previous_cents,a.details->>'newCents' AS new_cents,
 a.details->'profileVersion' AS profile_version,a.details->>'reason' AS reason,NULL::text AS exposure_source
 FROM public.audit_logs a WHERE a.entity_type='manager_profile' AND a.entity_id=profile_id AND a.action='manager.exposure.update'
 UNION ALL
 SELECT a.id,a.actor_id,a.created_at,'initial_approval'::text,NULL::text,a.details->>'exposureLimitCents',
 NULL::jsonb,a.details->>'overrideReason',CASE WHEN a.details->>'exposureSource' IN ('default','owner_override') THEN a.details->>'exposureSource' ELSE NULL END
 FROM public.audit_logs a JOIN public.applications ap ON ap.id=a.entity_id AND ap.party_id=p_party AND ap.application_type='manager_registration' AND ap.status='approved'
 WHERE a.entity_type='application' AND a.action='manager.approved' AND a.actor_id IS NOT NULL
 AND a.details->>'exposureLimitCents' ~ '^[0-9]{1,18}) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) TO shehnat_api_staff_review;

-- Conservative lifecycle candidate: never interrupt a broker with an active
-- listing or active shareholder designation. Outstanding commitment takeover
-- requires a separate approved policy; this command does not cancel or settle.
CREATE FUNCTION public.owner_deal_broker_status(p_actor uuid,p_party uuid,p_profile_version integer,p_role_version integer,p_status text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; m public.manager_profiles%ROWTYPE; r public.party_roles%ROWTYPE; old_status text;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR p_profile_version IS NULL OR p_profile_version<1 OR p_role_version IS NULL OR p_role_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid status command' USING ERRCODE='22023'; END IF;
 SELECT * INTO pt FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO m FROM public.manager_profiles WHERE party_id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM 1 FROM public.users WHERE id=pt.user_id FOR SHARE;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='manager' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF m.version<>p_profile_version OR r.version<>p_role_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF r.status NOT IN ('active','suspended') OR r.status=p_status OR r.revoked_at IS NOT NULL OR m.approved_at IS NULL OR r.approved_at IS NULL OR r.approved_by IS NULL THEN RAISE EXCEPTION 'invalid status transition' USING ERRCODE='22023'; END IF;
 IF p_status='suspended' THEN
  IF EXISTS(SELECT 1 FROM public.listings WHERE manager_party_id=p_party AND status NOT IN ('draft','returned','rejected','withdrawn','cancelled','completed')) OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' AND status='active') THEN RAISE EXCEPTION 'broker commitments require separate review' USING ERRCODE='23514'; END IF;
 ELSE
  IF pt.status<>'active' OR pt.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=m.registration_country_id AND is_active) OR m.exposure_limit IS NULL OR m.exposure_limit<=0 OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND account_type='customer' AND status='active') OR EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p_party AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (pt.residence_country_id,m.registration_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'broker not eligible for reactivation' USING ERRCODE='23514'; END IF;
 END IF;
 old_status:=r.status;
 UPDATE public.party_roles SET status=p_status,version=version+1,updated_at=now(),suspended_at=CASE WHEN p_status='suspended' THEN now() ELSE NULL END,reason=btrim(p_reason) WHERE id=r.id RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','manager.role.'||p_status,'party_role',r.id,jsonb_build_object('partyId',p_party,'from',old_status,'to',p_status,'profileVersion',m.version,'roleVersion',r.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'profileVersion',m.version,'roleVersion',r.version);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) TO shehnat_api_staff_review;
COMMIT;
 AND a.details->>'exposureLimitCents' !~ '^0+) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) TO shehnat_api_staff_review;

-- Conservative lifecycle candidate: never interrupt a broker with an active
-- listing or active shareholder designation. Outstanding commitment takeover
-- requires a separate approved policy; this command does not cancel or settle.
CREATE FUNCTION public.owner_deal_broker_status(p_actor uuid,p_party uuid,p_profile_version integer,p_role_version integer,p_status text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; m public.manager_profiles%ROWTYPE; r public.party_roles%ROWTYPE; old_status text;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR p_profile_version IS NULL OR p_profile_version<1 OR p_role_version IS NULL OR p_role_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid status command' USING ERRCODE='22023'; END IF;
 SELECT * INTO pt FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO m FROM public.manager_profiles WHERE party_id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM 1 FROM public.users WHERE id=pt.user_id FOR SHARE;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='manager' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF m.version<>p_profile_version OR r.version<>p_role_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF r.status NOT IN ('active','suspended') OR r.status=p_status OR r.revoked_at IS NOT NULL OR m.approved_at IS NULL OR r.approved_at IS NULL OR r.approved_by IS NULL THEN RAISE EXCEPTION 'invalid status transition' USING ERRCODE='22023'; END IF;
 IF p_status='suspended' THEN
  IF EXISTS(SELECT 1 FROM public.listings WHERE manager_party_id=p_party AND status NOT IN ('draft','returned','rejected','withdrawn','cancelled','completed')) OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' AND status='active') THEN RAISE EXCEPTION 'broker commitments require separate review' USING ERRCODE='23514'; END IF;
 ELSE
  IF pt.status<>'active' OR pt.kyc_status<>'approved' OR m.exposure_limit IS NULL OR m.exposure_limit<=0 OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND account_type='customer' AND status='active') OR EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p_party AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (pt.residence_country_id,m.registration_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'broker not eligible for reactivation' USING ERRCODE='23514'; END IF;
 END IF;
 old_status:=r.status;
 UPDATE public.party_roles SET status=p_status,version=version+1,updated_at=now(),suspended_at=CASE WHEN p_status='suspended' THEN now() ELSE NULL END,reason=btrim(p_reason) WHERE id=r.id RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','manager.role.'||p_status,'party_role',r.id,jsonb_build_object('partyId',p_party,'from',old_status,'to',p_status,'profileVersion',m.version,'roleVersion',r.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'profileVersion',m.version,'roleVersion',r.version);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) TO shehnat_api_staff_review;
COMMIT;

 ) h WHERE p_before IS NULL OR h.id<p_before ORDER BY h.id DESC LIMIT (p_limit+1)) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) TO shehnat_api_staff_review;

-- Conservative lifecycle candidate: never interrupt a broker with an active
-- listing or active shareholder designation. Outstanding commitment takeover
-- requires a separate approved policy; this command does not cancel or settle.
CREATE FUNCTION public.owner_deal_broker_status(p_actor uuid,p_party uuid,p_profile_version integer,p_role_version integer,p_status text,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt public.parties%ROWTYPE; m public.manager_profiles%ROWTYPE; r public.party_roles%ROWTYPE; old_status text;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL OR p_status NOT IN ('active','suspended') OR p_profile_version IS NULL OR p_profile_version<1 OR p_role_version IS NULL OR p_role_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid status command' USING ERRCODE='22023'; END IF;
 SELECT * INTO pt FROM public.parties WHERE id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO m FROM public.manager_profiles WHERE party_id=p_party FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM 1 FROM public.users WHERE id=pt.user_id FOR SHARE;
 SELECT * INTO r FROM public.party_roles WHERE party_id=p_party AND role_code='manager' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF m.version<>p_profile_version OR r.version<>p_role_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 IF r.status NOT IN ('active','suspended') OR r.status=p_status OR r.revoked_at IS NOT NULL OR m.approved_at IS NULL OR r.approved_at IS NULL OR r.approved_by IS NULL THEN RAISE EXCEPTION 'invalid status transition' USING ERRCODE='22023'; END IF;
 IF p_status='suspended' THEN
  IF EXISTS(SELECT 1 FROM public.listings WHERE manager_party_id=p_party AND status NOT IN ('draft','returned','rejected','withdrawn','cancelled','completed')) OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='shareholder' AND status='active') THEN RAISE EXCEPTION 'broker commitments require separate review' USING ERRCODE='23514'; END IF;
 ELSE
  IF pt.status<>'active' OR pt.kyc_status<>'approved' OR m.exposure_limit IS NULL OR m.exposure_limit<=0 OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND account_type='customer' AND status='active') OR EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p_party AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (pt.residence_country_id,m.registration_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'broker not eligible for reactivation' USING ERRCODE='23514'; END IF;
 END IF;
 old_status:=r.status;
 UPDATE public.party_roles SET status=p_status,version=version+1,updated_at=now(),suspended_at=CASE WHEN p_status='suspended' THEN now() ELSE NULL END,reason=btrim(p_reason) WHERE id=r.id RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','manager.role.'||p_status,'party_role',r.id,jsonb_build_object('partyId',p_party,'from',old_status,'to',p_status,'profileVersion',m.version,'roleVersion',r.version,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('partyId',p_party,'status',r.status,'profileVersion',m.version,'roleVersion',r.version);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text) TO shehnat_api_staff_review;
COMMIT;
