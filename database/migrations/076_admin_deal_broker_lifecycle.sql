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
COMMIT;
