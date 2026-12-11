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
-- History only of this command's known audited schema; historical approval
-- records are not guessed or represented as amendment receipts.
CREATE FUNCTION public.owner_deal_broker_exposure_history(p_actor uuid,p_party uuid,p_before uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean; profile_id uuid;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT id INTO profile_id FROM public.manager_profiles WHERE party_id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
 SELECT a.id,a.actor_id,a.created_at,a.details->>'previousCents' AS previous_cents,a.details->>'newCents' AS new_cents,
 a.details->'profileVersion' AS profile_version,a.details->>'reason' AS reason
 FROM public.audit_logs a WHERE a.entity_type='manager_profile' AND a.entity_id=profile_id AND a.action='manager.exposure.update'
 AND (p_before IS NULL OR a.id<p_before) ORDER BY a.id DESC LIMIT (p_limit+1)) q;
 more:=jsonb_array_length(result)>p_limit;items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text),public.owner_deal_broker_exposure_history(uuid,uuid,uuid,integer) TO shehnat_api_staff_review;
COMMIT;
